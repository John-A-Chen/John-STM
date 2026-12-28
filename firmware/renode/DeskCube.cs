// The parts of board 3 that Renode doesn't have: the STM32U575's clock control, DMA and OCTOSPI,
// plus the screen, touch, charger and vibration chips. CubeLink joins them to the simulator window.
using System;
using System.Collections.Generic;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Threading;
using Antmicro.Renode.Core;
using Antmicro.Renode.Logging;
using Antmicro.Renode.Peripherals;
using Antmicro.Renode.Peripherals.Bus;
using Antmicro.Renode.Peripherals.GPIOPort;
using Antmicro.Renode.Peripherals.I2C;
using Antmicro.Renode.Peripherals.Sensors;
using Antmicro.Renode.Peripherals.Timers;
using Antmicro.Renode.Time;

namespace Antmicro.Renode.Peripherals.DeskCube
{
    // Clock and power control. Every "ready" bit follows its "on" bit straight away.
    public class U5Clocks : IDoubleWordPeripheral, IKnownSize
    {
        public U5Clocks() { Reset(); }

        public void Reset()
        {
            Array.Clear(r, 0, r.Length);
            r[0x00 / 4] = 0x00000035;       // MSI on
            r[0x08 / 4] = 0x44000000;       // MSI at 4 MHz
        }

        public uint ReadDoubleWord(long offset)
        {
            var v = r[offset / 4];
            if(offset == 0x00)
            {
                foreach(var on in new[] { 0, 4, 12, 16, 24, 26, 28 })
                {
                    var ready = on == 0 ? 2 : on + 1;
                    v = (v & ~(1u << ready)) | ((v >> on & 1) << ready);
                }
                v = (v & ~(1u << 10)) | ((v >> 8 & 1) << 10);
            }
            if(offset == 0x1C) v = (v & ~0xCu) | ((v & 3) << 2);
            return v;
        }

        public void WriteDoubleWord(long offset, uint value) { r[offset / 4] = value; }

        public long Size => 0x400;
        private readonly uint[] r = new uint[0x100];
    }

    public class U5Power : IDoubleWordPeripheral, IKnownSize
    {
        public void Reset() { Array.Clear(r, 0, r.Length); }

        public uint ReadDoubleWord(long offset)
        {
            var v = r[offset / 4];
            if(offset == 0x0C) v |= 0xC000;                                 // voltage and booster ready
            if(offset == 0x3C) v = 0x8000 | (r[0x0C / 4] & 0x30000) | ((r[0x08 / 4] & 2));  // voltage in use
            return v;
        }

        public void WriteDoubleWord(long offset, uint value) { r[offset / 4] = value; }

        public long Size => 0x400;
        private readonly uint[] r = new uint[0x100];
    }

    // One GPDMA channel, enough for memory to OCTOSPI.
    public class U5Dma : IDoubleWordPeripheral, IKnownSize
    {
        public U5Dma(IMachine machine) { this.machine = machine; }

        public GPIO IRQ { get; } = new GPIO();

        public void Reset() { Array.Clear(r, 0, r.Length); IRQ.Unset(); }

        public uint ReadDoubleWord(long offset)
        {
            if(offset == 0x0C) return (r[0x60 / 4] & 0x7F00) != 0 ? 1u : 0;
            return r[offset / 4];
        }

        public void WriteDoubleWord(long offset, uint value)
        {
            if(offset == 0x5C) r[0x60 / 4] &= ~(value & 0x7F00);
            else if(offset == 0x64 && (value & 2) != 0) { r[0x64 / 4] = 0; r[0x60 / 4] = 1; }
            else r[offset / 4] = value;
            Update();
        }

        // Called by the peripheral that wants data.
        public byte[] Take(ulong destination)
        {
            if((r[0x64 / 4] & 1) == 0 || r[0xA0 / 4] != destination)
            {
                this.Log(LogLevel.Error, "The screen bus asked for data but no DMA channel is set up for it");
                return null;
            }
            var count = (int)(r[0x98 / 4] & 0xFFFF);
            return machine.SystemBus.ReadBytes((ulong)r[0x9C / 4], count);
        }

        public void Finish()
        {
            r[0x98 / 4] &= 0xFFFF0000;
            r[0x64 / 4] &= ~1u;
            r[0x60 / 4] |= 0x301;           // idle, block done, half done
            Update();
        }

        private void Update() { IRQ.Set((r[0x60 / 4] & r[0x64 / 4] & 0x7F00) != 0); }

        public long Size => 0x1000;
        private readonly uint[] r = new uint[0x400];
        private readonly IMachine machine;
    }

    // OCTOSPI in indirect write mode, joined to the screen.
    public class U5OctoSpi : IDoubleWordPeripheral, IBytePeripheral, IKnownSize
    {
        public U5OctoSpi(IMachine machine, U5Dma dma, Co5300 screen)
        {
            this.machine = machine;
            this.dma = dma;
            this.screen = screen;
        }

        public GPIO IRQ { get; } = new GPIO();

        public void Reset()
        {
            Array.Clear(r, 0, r.Length);
            data.Clear();
            done = busy = false;
            IRQ.Unset();
        }

        public uint ReadDoubleWord(long offset)
        {
            if(offset == 0x20) return (done ? 2u : 0) | 4u | (busy ? 0x20u : 0);
            return r[offset / 4];
        }

        public void WriteDoubleWord(long offset, uint value)
        {
            if(offset == 0x50)
            {
                for(var i = 0; i < 4; i++) Push((byte)(value >> (8 * i)));
                return;
            }
            if(offset == 0x24)
            {
                if((value & 2) != 0) done = false;
                Update();
                return;
            }
            r[offset / 4] = value;
            switch(offset)
            {
                case 0x00: Update(); if((value & 5) == 5) StartDma(); break;
                case 0x110: if(!HasAddress) Start(); break;
                case 0x48: if(HasAddress) Start(); break;
            }
        }

        public byte ReadByte(long offset) { return 0; }

        public void WriteByte(long offset, byte value)
        {
            if(offset == 0x50) Push(value);
            else this.Log(LogLevel.Warning, "Byte write to register 0x{0:X}", offset);
        }

        private bool HasAddress => (r[0x100 / 4] >> 8 & 7) != 0;
        private uint DataLines => r[0x100 / 4] >> 24 & 7;
        private int Length => (int)r[0x40 / 4] + 1;

        private void Start()
        {
            data.Clear();
            if(DataLines == 0) Send();
            else busy = true;
        }

        private void Push(byte b)
        {
            if(!busy) return;
            data.Add(b);
            if(data.Count == Length) Send();
        }

        private void Send()
        {
            screen.Receive((byte)r[0x110 / 4], r[0x48 / 4], DataLines, data.ToArray());
            data.Clear();
            busy = false;
            done = true;
            Update();
        }

        private void StartDma()
        {
            if(!busy) return;
            var bytes = dma.Take(0x420D1450);
            if(bytes == null) return;
            if(bytes.Length != Length) this.Log(LogLevel.Error, "DMA has {0} bytes but the screen was promised {1}", bytes.Length, Length);
            // Take as long as the real bus would: 160 MHz through the prescaler, half a byte per clock.
            var clocks = (ulong)bytes.Length * 2 * ((r[0x0C / 4] & 0xFF) + 1);
            machine.ScheduleAction(TimeInterval.FromMicroseconds(clocks / 160), _ =>
            {
                data.AddRange(bytes);
                r[0] &= ~4u;
                Send();
                dma.Finish();
            });
        }

        private void Update() { IRQ.Set(done && (r[0] & 0x20000) != 0); }

        public long Size => 0x400;
        private bool done, busy;
        private readonly List<byte> data = new List<byte>();
        private readonly uint[] r = new uint[0x100];
        private readonly IMachine machine;
        private readonly U5Dma dma;
        private readonly Co5300 screen;
    }

    // The screen's driver chip. Refuses anything the real one would ignore, and says why in the log.
    // Pins: 0 supply on, 1 reset (high to run), 2 VCI enable.
    public class Co5300 : IPeripheral, IGPIOReceiver
    {
        public Co5300(IMachine machine) { this.machine = machine; Reset(); }

        public GPIO TearingEffect { get; } = new GPIO();

        public void Reset()
        {
            Array.Clear(pins, 0, pins.Length);
            PowerUp();
            refresh?.Dispose();
            // 60 refreshes a second, with the signal high for an eighth of each one.
            refresh = machine.ObtainManagedThread(() =>
            {
                part = (part + 1) % 8;
                TearingEffect.Set(awake && tearing && part == 0);
            }, 480);
            refresh.Start();
        }

        private void PowerUp()
        {
            awake = lit = tearing = formatSet = false;
            brightness = 0;
            TearingEffect.Set(false);
            Changed?.Invoke();
        }

        public void OnGPIO(int number, bool value)
        {
            if(pins[number] == value) return;
            pins[number] = value;
            if(!value) PowerUp();
            if(number == 1 && value && !pins[0]) this.Log(LogLevel.Error, "Reset released before the screen supply is on");
        }

        public void Receive(byte instruction, uint address, uint dataLines, byte[] data)
        {
            var command = (byte)(address >> 8);
            if(!pins.All(x => x)) { this.Log(LogLevel.Error, "Command 0x{0:X2} sent while the screen is off or in reset", command); return; }
            if((address & 0xFF00FF) != 0) { this.Log(LogLevel.Error, "Bad address 0x{0:X6}", address); return; }

            if(instruction == 0x32)
            {
                if(command != 0x2C) this.Log(LogLevel.Error, "0x32 is for pixels, not command 0x{0:X2}", command);
                else if(dataLines != 3) this.Log(LogLevel.Error, "Pixels must use four data lines");
                else Pixels(data);
                return;
            }
            if(instruction != 0x02) { this.Log(LogLevel.Error, "Unknown instruction 0x{0:X2}", instruction); return; }
            if(data.Length > 0 && dataLines != 1) this.Log(LogLevel.Error, "Command data must use one line");

            switch(command)
            {
                case 0x10: awake = false; break;
                case 0x11: awake = true; break;
                case 0x28: lit = false; break;
                case 0x29: lit = true; break;
                case 0x2A: x1 = data[0] << 8 | data[1]; x2 = data[2] << 8 | data[3]; CheckWindow(x1, x2); break;
                case 0x2B: y1 = data[0] << 8 | data[1]; y2 = data[2] << 8 | data[3]; CheckWindow(y1, y2); break;
                case 0x35: tearing = true; break;
                case 0x3A: formatSet = data[0] == 0x55; if(!formatSet) this.Log(LogLevel.Error, "This model only knows 16-bit colour"); break;
                case 0x51: brightness = data[0]; break;
                case 0x53: case 0x63: case 0xC4: case 0xFE: break;
                default: this.Log(LogLevel.Warning, "Command 0x{0:X2} isn't modelled", command); break;
            }
            Changed?.Invoke();
        }

        private void CheckWindow(int from, int to)
        {
            if(from % 2 != 0 || to % 2 != 1 || to < from || to >= 480) this.Log(LogLevel.Error, "Window {0} to {1} must start even, end odd and fit in 480", from, to);
        }

        private void Pixels(byte[] data)
        {
            if(!formatSet) { this.Log(LogLevel.Error, "Pixels sent before the colour format was set"); return; }
            int w = x2 - x1 + 1, h = y2 - y1 + 1;
            if(data.Length != w * h * 2) { this.Log(LogLevel.Error, "{0} bytes sent for a window that needs {1}", data.Length, w * h * 2); return; }
            Frames++;
            Drawn?.Invoke(x1, y1, w, h, data);
        }

        public bool On => awake && lit && pins.All(x => x);
        public int Percent => (brightness * 100 + 127) / 255;
        public ulong Frames { get; private set; }
        public event Action<int, int, int, int, byte[]> Drawn;
        public event Action Changed;

        private bool awake, lit, tearing, formatSet;
        private int x1, x2, y1, y2, brightness, part;
        private IManagedThread refresh;
        private readonly bool[] pins = new bool[3];
        private readonly IMachine machine;
    }

    // Touch chip. Pin 0 is reset.
    public class Cst9220 : II2CPeripheral, IGPIOReceiver
    {
        public Cst9220() { Reset(); }

        public GPIO IRQ { get; } = new GPIO();
        public bool Missing { get; set; }

        public void Reset() { IRQ.Set(true); running = false; address = 0; wasDown = false; }
        public void OnGPIO(int number, bool value) { running = value; }

        public void Write(byte[] data)
        {
            if(data.Length >= 2) address = (ushort)(data[0] << 8 | data[1]);
        }

        public byte[] Read(int count = 1)
        {
            var d = new byte[count];
            if(Missing || !running) return d;
            if(address == 0xD204 && count >= 4) { d[2] = 0x20; d[3] = 0x92; }
            if(address == 0xD000 && count >= 7)
            {
                d[0] = (byte)(down ? 0x06 : 0x00);
                d[1] = (byte)(x >> 4);
                d[2] = (byte)(y >> 4);
                d[3] = (byte)((x & 15) << 4 | (y & 15));
                d[5] = 1;
                d[6] = 0xAB;
            }
            return d;
        }

        public void FinishTransmission() { }

        // Called 100 times a second. Pulls the interrupt low while touched, and once more on release.
        public void Set(bool isDown, int newX, int newY)
        {
            down = isDown; x = newX; y = newY;
            if(running && !Missing && (down || wasDown)) { IRQ.Set(false); IRQ.Set(true); }
            wasDown = down;
        }

        private bool running, down, wasDown;
        private int x, y;
        private ushort address;
    }

    // Charger and battery gauge.
    public class Axp2101 : II2CPeripheral
    {
        public Axp2101() { Reset(); }

        public GPIO IRQ { get; } = new GPIO();
        public bool Missing { get; set; }
        public bool PoweredOff { get; private set; }

        public void Reset()
        {
            Array.Clear(r, 0, r.Length);
            r[0x03] = 0x4A;
            r[0x41] = 0xFC;
            r[0x55] = 0x58;
            PoweredOff = false;
            IRQ.Set(true);
        }

        // Renode may send the register number and the values as separate messages.
        public void Write(byte[] data)
        {
            if(data.Length == 0) return;
            if(!named) pointer = data[0];
            foreach(var b in named ? data : data.Skip(1))
            {
                if(pointer >= 0x48 && pointer <= 0x4A) r[pointer] &= (byte)~b;
                else r[pointer] = b;
                if(pointer == 0x10 && (b & 1) != 0) { PoweredOff = true; this.Log(LogLevel.Info, "The firmware switched the cube off"); }
                pointer++;
            }
            named = true;
            Update();
        }

        public byte[] Read(int count = 1)
        {
            var d = new byte[count];
            for(var i = 0; i < count; i++) d[i] = Missing ? (byte)0 : r[pointer++];
            return d;
        }

        public void FinishTransmission() { named = false; }

        public void Set(int percent, int mv, bool external)
        {
            r[0x00] = (byte)(0x08 | (external ? 0x20 : 0));
            r[0x01] = (byte)(external && percent < 100 ? 0x32 : external ? 0x14 : 0x55);
            r[0x34] = (byte)(mv >> 8);
            r[0x35] = (byte)mv;
            r[0xA4] = (byte)percent;
        }

        public void PressButton() { r[0x49] |= 8; Update(); }

        private void Update() { IRQ.Set(Missing || (r[0x48] & r[0x40]) + (r[0x49] & r[0x41]) + (r[0x4A] & r[0x42]) == 0); }

        private bool named;             // the register number has arrived
        private byte pointer;
        private readonly byte[] r = new byte[256];
    }

    // Vibration driver. Pin 0 is its enable.
    public class Drv2605 : II2CPeripheral, IGPIOReceiver
    {
        public Drv2605() { Reset(); }

        public bool Missing { get; set; }
        public int Played;

        public void Reset() { Array.Clear(r, 0, r.Length); r[0] = 0xE0; r[1] = 0x40; enabled = false; }
        public void OnGPIO(int number, bool value) { enabled = value; }

        // Renode may send the register number and the values as separate messages.
        public void Write(byte[] data)
        {
            if(data.Length == 0) return;
            if(!named) pointer = data[0];
            foreach(var b in named ? data : data.Skip(1))
            {
                r[pointer] = b;
                if(pointer == 0x0C && (b & 1) != 0)
                {
                    if(Missing || !enabled || (r[1] & 0x47) != 0 || r[4] == 0) this.Log(LogLevel.Error, "Told to play but not ready");
                    else Interlocked.Increment(ref Played);
                }
                pointer++;
            }
            named = true;
        }

        public byte[] Read(int count = 1)
        {
            var d = new byte[count];
            for(var i = 0; i < count; i++) d[i] = Missing || !enabled ? (byte)0 : r[pointer++];
            return d;
        }

        public void FinishTransmission() { named = false; }

        private bool enabled;
        private bool named;             // the register number has arrived
        private byte pointer;
        private readonly byte[] r = new byte[256];
    }

    // RV-3028-C7 clock. It has its own supply and crystal, so it keeps counting when the processor restarts.
    public class Rv3028 : II2CPeripheral
    {
        public Rv3028(IMachine machine) { this.machine = machine; r[0x0E] = 1; r[0x28] = 0x33; start = new DateTime(2000, 1, 1); }

        public bool Missing { get; set; }
        public void Reset() { named = false; }

        public void Write(byte[] data)
        {
            if(data.Length == 0) return;
            if(!named) pointer = data[0];
            foreach(var b in named ? data : data.Skip(1))
            {
                if(pointer <= 0x06) Change(pointer, b);
                else r[pointer] = b;
                pointer++;
            }
            named = true;
        }

        public byte[] Read(int count = 1)
        {
            var time = Digits(Now);
            var d = new byte[count];
            for(var i = 0; i < count; i++, pointer++) d[i] = Missing ? (byte)0 : pointer < 7 ? time[pointer] : r[pointer];
            return d;
        }

        public void FinishTransmission() { named = false; }

        // The digits are written one at a time, so the date may not be a real one until the last of them.
        private void Change(int register, byte bcd)
        {
            if(!unfinished) written = Digits(Now);
            written[register] = bcd;
            unfinished = true;
            var n = written.Select(v => (v >> 4) * 10 + (v & 15)).ToArray();
            try { start = new DateTime(2000 + n[6], n[5], n[4], n[2], n[1], n[0]) - Elapsed; unfinished = false; }
            catch(ArgumentOutOfRangeException) { }
        }

        private static byte[] Digits(DateTime t)
        {
            return new[] { t.Second, t.Minute, t.Hour, (int)t.DayOfWeek, t.Day, t.Month, t.Year % 100 }.Select(v => (byte)(v / 10 << 4 | v % 10)).ToArray();
        }

        private TimeSpan Elapsed => TimeSpan.FromSeconds(machine.ElapsedVirtualTime.TimeElapsed.TotalSeconds);
        private DateTime Now => start + Elapsed;

        private readonly IMachine machine;
        private DateTime start;
        private byte[] written;
        private bool unfinished;
        private bool named;             // the register number has arrived
        private byte pointer;
        private readonly byte[] r = new byte[256];
    }

    // Renode's own LIS2DW12, in a socket so it can be left off the board.
    public class MotionSocket : II2CPeripheral
    {
        public MotionSocket(IMachine machine) { Sensor = new LIS2DW12(machine); Reset(); }

        public LIS2DW12 Sensor { get; }
        public bool Missing { get; set; }
        public void Reset() { Sensor.Reset(); }
        public void Write(byte[] data) { Sensor.Write(data); }
        public byte[] Read(int count = 1) { var d = Sensor.Read(count); return Missing ? new byte[count] : d; }
        public void FinishTransmission() { Sensor.FinishTransmission(); }
    }

    // Talks to the simulator window (sim/renode.c) and passes its controls to the parts above.
    public class CubeLink : IPeripheral, IDisposable
    {
        public CubeLink(IMachine machine, Co5300 screen, Cst9220 touch, Axp2101 charger, Drv2605 vibration, MotionSocket motion, Rv3028 clock, STM32_Timer buzzer, int port = 5475)
        {
            this.machine = machine; this.screen = screen; this.touch = touch; this.charger = charger;
            this.vibration = vibration; this.motion = motion; this.clock = clock; this.buzzer = buzzer;
            screen.Drawn += (x, y, w, h, data) =>
            {
                var m = new byte[9 + data.Length];
                m[0] = (byte)'F';
                var n = new[] { x, y, w, h };
                for(var i = 0; i < 4; i++) { m[1 + i * 2] = (byte)n[i]; m[2 + i * 2] = (byte)(n[i] >> 8); }
                Array.Copy(data, 0, m, 9, data.Length);
                Send(m);
            };
            listener = new TcpListener(IPAddress.Loopback, port);
            listener.Start();
            new Thread(Listen) { IsBackground = true }.Start();
            Reset();
        }

        public GPIO ButtonA { get; } = new GPIO();
        public GPIO ButtonB { get; } = new GPIO();

        public void Reset()
        {
            steps?.Dispose();
            steps = machine.ObtainManagedThread(Step, 100);
            steps.Start();
            applied = false;
        }

        public void Dispose() { listener.Stop(); client?.Close(); }

        private void Listen()
        {
            try
            {
                while(true)
                {
                    client = listener.AcceptTcpClient();
                    client.NoDelay = true;
                    var s = client.GetStream();
                    lastStatus = -1;
                    stream = s;
                    var m = new byte[MessageSize];
                    try
                    {
                        while(true)
                        {
                            for(var n = 0; n < m.Length; )
                            {
                                var got = s.Read(m, n, m.Length - n);
                                if(got == 0) throw new System.IO.IOException();
                                n += got;
                            }
                            inputs = (byte[])m.Clone();
                        }
                    }
                    catch(System.IO.IOException) { stream = null; }
                }
            }
            catch(SocketException) { }
            catch(ObjectDisposedException) { }
        }

        private void Send(byte[] m)
        {
            var s = stream;
            if(s == null) return;
            try { lock(sending) { s.Write(m, 0, m.Length); } }
            catch(Exception) { stream = null; }
        }

        private static int Short(byte[] m, int i) { return (short)(m[i] | m[i + 1] << 8); }

        // Runs 100 times a second in the cube's own time.
        private void Step()
        {
            var m = inputs;
            if(m != null)
            {
                if(!applied) { presses = m[2]; restarts = m[3]; applied = true; }
                touch.Missing = (m[4] & 1) != 0;
                motion.Missing = (m[4] & 2) != 0;
                charger.Missing = (m[4] & 4) != 0;
                vibration.Missing = (m[4] & 8) != 0;
                clock.Missing = (m[4] & 16) != 0;
                if(m[3] != restarts) { restarts = m[3]; machine.RequestReset(); return; }
                ButtonA.Set((m[1] & 1) != 0);
                ButtonB.Set((m[1] & 2) != 0);
                charger.Set(m[5], Short(m, 6), (m[1] & 4) != 0);
                if(m[2] != presses) { presses = m[2]; charger.PressButton(); }
                motion.Sensor.AccelerationX = Short(m, 8) / 1000m;
                motion.Sensor.AccelerationY = Short(m, 10) / 1000m;
                motion.Sensor.AccelerationZ = Short(m, 12) / 1000m;
                touch.Set((m[1] & 8) != 0, Short(m, 14), Short(m, 16));
            }
            var beep = (buzzer.ReadDoubleWord(0x00) & 1) != 0 && (buzzer.ReadDoubleWord(0x20) & 0x100) != 0;
            var played = Interlocked.Exchange(ref vibration.Played, 0);
            var on = screen.On && !charger.PoweredOff;
            var status = (on ? 1 : 0) | screen.Percent << 1 | (beep ? 0x100 : 0);
            if(status == lastStatus && played == 0) return;
            lastStatus = status;
            Send(new byte[] { (byte)'S', (byte)(on ? 1 : 0), (byte)screen.Percent, (byte)(beep ? 1 : 0), (byte)played });
        }

        private const int MessageSize = 18;
        private volatile byte[] inputs;
        private volatile NetworkStream stream;
        private TcpClient client;
        private IManagedThread steps;
        private bool applied;
        private byte presses, restarts;
        private int lastStatus = -1;
        private readonly object sending = new object();
        private readonly TcpListener listener;
        private readonly IMachine machine;
        private readonly Co5300 screen;
        private readonly Cst9220 touch;
        private readonly Axp2101 charger;
        private readonly Drv2605 vibration;
        private readonly MotionSocket motion;
        private readonly Rv3028 clock;
        private readonly STM32_Timer buzzer;
    }
}
