{ Desk Cube board 3: wires "Power B3.SchDoc" and "Screen B3.SchDoc", then titles
  and sizes all four sheets. U9, JP1, J7, U10 and L1 are placed beforehand from
  Manufacturer Part Search. The board 2 sheets are only read. Runs once. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    Sheet, OldSheet, PadSheet : ISch_Document;
    LogLines, Nets : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\BuildPowerAndScreen.log');
End;

Procedure AddToSheet(Obj : ISch_GraphicalObject);
Begin
    Sheet.RegisterSchObjectInContainer(Obj);
    SchServer.RobotManager.SendMessage(Sheet.I_ObjectAddress, c_BroadCast,
        SCHM_PrimitiveRegistration, Obj.I_ObjectAddress);
End;

Procedure Wire(X1, Y1, X2, Y2 : Integer);
Var W : ISch_Wire;
Begin
    W := SchServer.SchObjectFactory(eWire, eCreate_GlobalCopy);
    W.Location := Point(X1, Y1);
    W.InsertVertex := 1; W.SetState_Vertex(1, Point(X1, Y1));
    W.InsertVertex := 2; W.SetState_Vertex(2, Point(X2, Y2));
    AddToSheet(W);
End;

{ One stub out of a pin, ending in whatever the net needs. }
Procedure Finish(Pin : ISch_Pin; Net : String; StubMils : Integer);
Var
    Loc : TLocation;
    X, Y, EX, EY, Len, Stub, DX, DY : Integer;
    Lbl : ISch_NetLabel;
    Pwr : ISch_PowerObject;
    Prt : ISch_Port;
    NoErc : ISch_NoERC;
    Kind : String;
Begin
    Loc := Pin.Location;
    Len := Pin.PinLength;
    DX := 0; DY := 0;
    If Pin.Orientation = eRotate0 Then DX := 1;
    If Pin.Orientation = eRotate90 Then DY := 1;
    If Pin.Orientation = eRotate180 Then DX := -1;
    If Pin.Orientation = eRotate270 Then DY := -1;
    X := Loc.X + DX * Len;
    Y := Loc.Y + DY * Len;

    If Net = '' Then
    Begin
        NoErc := SchServer.SchObjectFactory(eNoERC, eCreate_GlobalCopy);
        NoErc.Location := Point(X, Y);
        AddToSheet(NoErc);
        Exit;
    End;

    Stub := MilsToCoord(StubMils);
    EX := X + DX * Stub;
    EY := Y + DY * Stub;
    Wire(X, Y, EX, EY);

    { Net strings carry their kind: "P:" power port, "O:" port, "L:" label }
    Kind := Copy(Net, 1, 2);
    Net := Copy(Net, 3, Length(Net));

    If Kind = 'P:' Then
    Begin
        Pwr := SchServer.SchObjectFactory(ePowerObject, eCreate_GlobalCopy);
        Pwr.Location := Point(EX, EY);
        Pwr.Orientation := Pin.Orientation;
        If Net = 'GND' Then Pwr.Style := ePowerGndPower Else Pwr.Style := ePowerBar;
        Pwr.Text := Net;
        Pwr.ShowNetName := True;
        AddToSheet(Pwr);
    End
    Else If Kind = 'O:' Then
    Begin
        Prt := SchServer.SchObjectFactory(ePort, eCreate_GlobalCopy);
        If DX < 0 Then Prt.Location := Point(EX - MilsToCoord(1100), EY)
        Else Prt.Location := Point(EX, EY);
        Prt.Style := ePortLeftRight;
        Prt.IOType := ePortBidirectional;
        Prt.Alignment := eHorizontalCentreAlign;
        Prt.Width := MilsToCoord(1100);
        Prt.Name := Net;
        AddToSheet(Prt);
        { ports don't name nets here, so label the wire as well }
        Lbl := SchServer.SchObjectFactory(eNetLabel, eCreate_GlobalCopy);
        If DX < 0 Then Lbl.Location := Point(EX, EY) Else Lbl.Location := Point(X, Y);
        Lbl.Text := Net;
        AddToSheet(Lbl);
    End
    Else
    Begin
        Lbl := SchServer.SchObjectFactory(eNetLabel, eCreate_GlobalCopy);
        { a label reads left to right, so anchor it at the left end of the stub }
        If DX < 0 Then Lbl.Location := Point(EX, EY) Else Lbl.Location := Point(X, Y);
        If DY <> 0 Then
        Begin
            Lbl.Orientation := eRotate90;
            If DY < 0 Then Lbl.Location := Point(EX, EY) Else Lbl.Location := Point(X, Y);
        End;
        Lbl.Text := Net;
        AddToSheet(Lbl);
    End;
End;

{ Nets holds "designator=K:NET"; an unlisted pin gets a no-connect cross. }
Procedure Connect(Comp : ISch_Component; StubMils : Integer);
Var
    It : ISch_Iterator;
    Pin : ISch_Pin;
    Count : Integer;
Begin
    Count := 0;
    It := Comp.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePin));
    Pin := It.FirstSchObject;
    While Pin <> Nil Do
    Begin
        Finish(Pin, Nets.Values[Pin.Designator], StubMils);
        Count := Count + 1;
        Pin := It.NextSchObject;
    End;
    Comp.SchIterator_Destroy(It);
    Note(Comp.Designator.Text + ' placed, pins: ' + IntToStr(Count));
End;

Function PlaceFromLib(LibFile, LibRef, Des, Value : String; X, Y : Integer) : ISch_Component;
Var C : ISch_Component;
Begin
    Result := Nil;
    C := SchServer.LoadComponentFromLibrary(LibRef, Base + 'libraries\' + LibFile);
    If C = Nil Then
    Begin
        Note('FAILED to load ' + LibRef + ' from ' + LibFile);
        Exit;
    End;
    C.MoveToXY(MilsToCoord(X), MilsToCoord(Y));
    AddToSheet(C);
    C.Designator.Text := Des;
    If Value <> '' Then C.Comment.Text := Value;
    Result := C;
End;

Function CopyFromOld(Des : String; X, Y : Integer) : ISch_Component;
Var
    It : ISch_Iterator;
    C, N : ISch_Component;
Begin
    Result := Nil;
    It := OldSheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent));
    C := It.FirstSchObject;
    While C <> Nil Do
    Begin
        If C.Designator.Text = Des Then
        Begin
            N := C.Replicate;
            N.MoveToXY(MilsToCoord(X), MilsToCoord(Y));
            AddToSheet(N);
            Result := N;
            Break;
        End;
        C := It.NextSchObject;
    End;
    OldSheet.SchIterator_Destroy(It);
    If Result = Nil Then Note('FAILED to find ' + Des + ' on the old sheet');
End;


Function PinCount(C : ISch_Component) : Integer;
Var It : ISch_Iterator; P : ISch_Pin;
Begin
    Result := 0;
    It := C.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePin));
    P := It.FirstSchObject;
    While P <> Nil Do
    Begin
        Result := Result + 1;
        P := It.NextSchObject;
    End;
    C.SchIterator_Destroy(It);
End;

{ a part already on the sheet, found by its "U?" style designator and pin count }
Function Placed(Mark : String; Pins : Integer; Des : String; X, Y : Integer) : ISch_Component;
Var It : ISch_Iterator; C : ISch_Component;
Begin
    Result := Nil;
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent));
    C := It.FirstSchObject;
    While C <> Nil Do
    Begin
        If (C.Designator.Text = Mark) And (PinCount(C) = Pins) Then Result := C;
        C := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
    If Result = Nil Then
    Begin
        Note('FAILED to find the placed part for ' + Des);
        Exit;
    End;
    Result.MoveToXY(MilsToCoord(X), MilsToCoord(Y));
    { announce the change, or the compiler keeps seeing the old "U?" }
    SchServer.RobotManager.SendMessage(Result.Designator.I_ObjectAddress, c_BroadCast,
        SCHM_BeginModify, c_NoEventData);
    Result.Designator.Text := Des;
    SchServer.RobotManager.SendMessage(Result.Designator.I_ObjectAddress, c_BroadCast,
        SCHM_EndModify, c_NoEventData);
End;

Function WireCount : Integer;
Var It : ISch_Iterator; O : ISch_GraphicalObject;
Begin
    Result := 0;
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eWire));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        Result := Result + 1;
        O := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
End;

{ Spec is "1=K:NET;2=K:NET"; pins left out get a no-connect cross. }
Procedure Hook(Comp : ISch_Component; Spec : String);
Var P : Integer;
Begin
    If Comp = Nil Then Exit;
    Nets.Clear;
    While Spec <> '' Do
    Begin
        P := Pos(';', Spec);
        If P = 0 Then
        Begin
            Nets.Add(Spec);
            Spec := '';
        End
        Else
        Begin
            Nets.Add(Copy(Spec, 1, P - 1));
            Spec := Copy(Spec, P + 1, Length(Spec));
        End;
    End;
    Connect(Comp, 300);
End;

Procedure Capacitor(Des, Value : String; X, Y : Integer; Spec : String);
Begin
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'C_0603', Des, Value, X, Y), Spec);
End;

{ the generic resistor stands upright: pin 2 on top, pin 1 underneath }
Procedure Resistor(Des, Value : String; X, Y : Integer; Top, Bottom : String);
Begin
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'R RC0603', Des, Value, X, Y),
        '2=' + Top + ';1=' + Bottom);
End;

{ a named stub ending in a port, for nets whose only pin is vertical }
Procedure PortStub(Net : String; X, Y : Integer);
Var L : ISch_NetLabel; P : ISch_Port;
Begin
    Wire(MilsToCoord(X), MilsToCoord(Y), MilsToCoord(X + 700), MilsToCoord(Y));
    L := SchServer.SchObjectFactory(eNetLabel, eCreate_GlobalCopy);
    L.Location := Point(MilsToCoord(X), MilsToCoord(Y));
    L.Text := Net;
    AddToSheet(L);
    P := SchServer.SchObjectFactory(ePort, eCreate_GlobalCopy);
    P.Location := Point(MilsToCoord(X + 700), MilsToCoord(Y));
    P.Style := ePortLeftRight;
    P.IOType := ePortBidirectional;
    P.Alignment := eHorizontalCentreAlign;
    P.Width := MilsToCoord(1100);
    P.Name := Net;
    AddToSheet(P);
End;

{ every pad is a new copy of board 2's sideways wire pad }
Function Pad(Des : String; X, Y : Integer) : ISch_Component;
Var Keep : ISch_Document;
Begin
    Keep := OldSheet;
    OldSheet := PadSheet;
    Result := CopyFromOld('J3', X, Y);
    OldSheet := Keep;
    If Result <> Nil Then Result.Designator.Text := Des;
End;

Procedure BigCap(Des, Value : String; X, Y : Integer; Spec : String);
Begin
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'C_0805', Des, Value, X, Y), Spec);
End;

Procedure PutText(S : String; X, Y, Size : Integer; Bold : Boolean);
Var L : ISch_Label;
Begin
    L := SchServer.SchObjectFactory(eLabel, eCreate_GlobalCopy);
    L.Location := Point(MilsToCoord(X), MilsToCoord(Y));
    L.FontId := SchServer.FontManager.GetFontID(Size, 0, False, False, Bold, False, 'Arial');
    L.Text := S;
    AddToSheet(L);
End;

Procedure Title(S : String; X, Y : Integer);
Begin
    PutText(S, X, Y, 16, True);
End;

Procedure Remark(S : String; X, Y : Integer);
Begin
    PutText(S, X, Y, 10, False);
End;

{ the compiler needs both the A3 style and the matching custom size,
  or it measures the sheet as A4 and warns about everything outside that }
Procedure SetSize;
Begin
    Sheet.SheetStyle := eSheetA3;
    Sheet.UseCustomSheet := True;
    Sheet.CustomX := MilsToCoord(15500);
    Sheet.CustomY := MilsToCoord(11100);
End;

Function OpenSheet(Name : String) : ISch_Document;
Var D : IServerDocument;
Begin
    D := Client.OpenDocument('SCH', Base + Name);
    Client.ShowDocument(D);
    Result := SchServer.GetCurrentSchDocument;
End;

Procedure Touch(Name : String);
Var D : IServerDocument;
Begin
    SchServer.ProcessControl.PostProcess(Sheet, '');
    Sheet.GraphicallyInvalidate;
    D := Client.GetDocumentByPath(Base + Name);
    If D <> Nil Then D.Modified := True;
    Note(Name + ' done');
End;

{ a regulator output is a supply, so the rule check should treat it as one }
Procedure MakeSupplyPin(Des, PinNo : String);
Var It, It2 : ISch_Iterator; C : ISch_Component; P : ISch_Pin;
Begin
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent));
    C := It.FirstSchObject;
    While C <> Nil Do
    Begin
        If C.Designator.Text = Des Then
        Begin
            It2 := C.SchIterator_Create;
            It2.AddFilter_ObjectSet(MkSet(ePin));
            P := It2.FirstSchObject;
            While P <> Nil Do
            Begin
                If P.Designator = PinNo Then
                Begin
                    P.Electrical := eElectricPower;
                    Note(Des + ' pin ' + PinNo + ' set to power');
                End;
                P := It2.NextSchObject;
            End;
            C.SchIterator_Destroy(It2);
        End;
        C := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
End;

Procedure WirePower;
Begin
    Title('Wireless charging', 700, 10600);
    Hook(Placed('U?', 21, 'U9', 2600, 10200),
        '1=P:GND;2=L:AC1;3=L:BOOT1;4=P:VBUS;5=L:CLAMP1;6=L:COM1;9=P:GND;10=P:GND;11=P:GND;12=L:ILIM;13=L:QI_TS;14=L:FOD;15=L:COM2;16=L:CLAMP2;17=L:BOOT2;18=L:RECT;19=L:AC2;20=P:GND;21=P:GND');
    Capacitor('C29', '100nF 50V', 6000, 10200, '1=L:COIL_A;2=L:AC1');
    Capacitor('C42', '100nF 50V', 6000, 9700, '1=L:COIL_A;2=L:AC1');
    Capacitor('C44', 'DNF tune', 6000, 9200, '1=L:COIL_A;2=L:AC1');
    Capacitor('C30', '2.2nF 50V', 6000, 8700, '1=L:AC1;2=L:AC2');
    Capacitor('C43', 'DNF tune', 6000, 8200, '1=L:AC1;2=L:AC2');
    Capacitor('C31', '10nF 50V', 8200, 10200, '1=L:BOOT1;2=L:AC1');
    Capacitor('C32', '10nF 50V', 8200, 9700, '1=L:BOOT2;2=L:AC2');
    Capacitor('C33', '47nF 50V', 8200, 9200, '1=L:COM1;2=L:AC1');
    Capacitor('C34', '47nF 50V', 8200, 8700, '1=L:COM2;2=L:AC2');
    Capacitor('C35', '470nF 25V', 8200, 8200, '1=L:CLAMP1;2=L:AC1');
    Capacitor('C36', '470nF 25V', 8200, 7700, '1=L:CLAMP2;2=L:AC2');
    BigCap('C37', '10uF 25V', 10400, 10200, '1=L:RECT;2=P:GND');
    BigCap('C38', '10uF 25V', 10400, 9700, '1=L:RECT;2=P:GND');
    Capacitor('C39', '100nF 50V', 10400, 9200, '1=L:RECT;2=P:GND');
    BigCap('C40', '10uF 16V', 10400, 8700, '1=P:VBUS;2=P:GND');
    Capacitor('C41', '100nF', 10400, 8200, '1=P:VBUS;2=P:GND');
    Hook(Pad('J10', 12800, 10200), '1=L:COIL_A');
    Hook(Pad('J11', 12800, 9600), '1=L:AC2');
    Hook(Pad('J12', 14600, 10200), '1=P:VBUS');
    Hook(Pad('J13', 14600, 9600), '1=P:GND');
    Resistor('R33', '20k', 12000, 8100, 'L:RECT', 'L:FOD');
    Resistor('R34', '68', 12800, 8100, 'L:ILIM', 'L:FOD');
    Resistor('R35', '196', 13600, 8100, 'L:FOD', 'P:GND');
    Resistor('R36', '10k', 14400, 8100, 'L:QI_TS', 'P:GND');
    Title('Battery charger', 700, 7500);
    Hook(CopyFromOld('U5', 2400, 7100),
        '1=P:VSYS;2=P:VBUS;3=P:GND;4=P:VBUS;5=L:THERM;6=O:DOCK_N;7=O:CHG_STAT2;8=O:CHG_STAT1;9=P:GND;10=P:GND;11=P:GND;' +
        '12=L:PROG3;13=L:PROG1;14=P:VBAT;15=P:VBAT;16=P:VBAT;17=P:VBUS;18=P:VBUS;19=P:VBUS;20=P:VSYS;21=P:GND');
    Capacitor('C14', '10uF 10V', 6000, 7100, '1=P:VBAT;2=P:GND');
    Capacitor('C17', '4.7uF 10V', 6000, 6600, '1=P:VBAT;2=P:GND');
    Capacitor('C16', '4.7uF 10V', 6000, 6100, '1=P:VSYS;2=P:GND');
    Capacitor('C18', '4.7uF 16V', 6000, 5600, '1=P:VBUS;2=P:GND');
    Resistor('R18', '2k', 7600, 6200, 'L:PROG1', 'P:GND');
    Resistor('R19', '20k', 8400, 6200, 'L:PROG3', 'P:GND');
    Hook(CopyFromOld('R20', 9200, 7000),
        '1=L:THERM;2=P:GND');
    Hook(CopyFromOld('P2', 9400, 6000),
        '1=P:VBAT;2=P:GND');
    Title('Battery reading', 11200, 7500);
    Hook(CopyFromOld('Q4', 11800, 6700),
        '1=L:BATG;2=P:VBAT;3=L:BAT_SW');
    Hook(CopyFromOld('Q5', 13600, 6700),
        '1=L:BATB;2=P:GND;3=L:BATG');
    Resistor('R11', '100k', 11400, 4900, 'P:VBAT', 'L:BATG');
    Resistor('R12', '10k', 12200, 4900, 'L:ADC_BAT_EN', 'L:BATB');
    Resistor('R13', '100k', 13000, 4900, 'L:BAT_SW', 'L:ADC_BAT');
    Resistor('R14', '100k', 13800, 4900, 'L:ADC_BAT', 'P:GND');
    Capacitor('C15', '100nF', 13000, 4000, '1=L:ADC_BAT;2=P:GND');
    PortStub('ADC_BAT', 12600, 3400);
    PortStub('ADC_BAT_EN', 12600, 3000);
    Title('Off jumper and 3.3 V supply', 700, 4900);
    Hook(Placed('P?', 3, 'JP1', 1600, 4300),
        '1=P:VSYS;2=L:PWR_EN;3=P:GND');
    Resistor('R23', '100k', 2900, 3700, 'L:PWR_EN', 'P:GND');
    Hook(CopyFromOld('F1', 4000, 4300),
        '1=P:VSYS;2=L:LDO_IN');
    Hook(CopyFromOld('D9', 6000, 4100),
        '1=L:LDO_IN;2=P:GND');
    Capacitor('C19', '10uF 10V', 7200, 4400, '1=L:LDO_IN;2=P:GND');
    Capacitor('C20', '10uF 10V', 7200, 3900, '1=P:+3V3;2=P:GND');
    Hook(CopyFromOld('U6', 8900, 4300),
        '1=L:LDO_IN;2=P:GND;3=L:PWR_EN;5=P:+3V3');
    Hook(CopyFromOld('D8', 10200, 2600),
        '2=P:+3V3;1=L:LED_K');
    Resistor('R22', '470', 10800, 1600, 'L:LED_K', 'P:GND');
    Title('Test points', 700, 2600);
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP1', 'VBUS', 1200, 2000), '1=P:VBUS');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP2', 'VBAT', 1900, 2000), '1=P:VBAT');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP3', 'VSYS', 2600, 2000), '1=P:VSYS');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP4', '+3V3', 3300, 2000), '1=P:+3V3');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP5', 'VSCR', 4000, 2000), '1=P:VSCR');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP6', 'GND', 4700, 2000), '1=P:GND');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP7', 'RECT', 5400, 2000), '1=L:RECT');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP8', 'I2C_SCL', 6100, 2000), '1=L:I2C_SCL');
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', 'TP9', 'I2C_SDA', 6800, 2000), '1=L:I2C_SDA');
    PortStub('I2C_SCL', 7300, 2100);
    PortStub('I2C_SDA', 7300, 1700);
    Remark('C29, C30, C42 to C44: starting values. Set them from the measured coil.', 700, 7850);
End;

Procedure WireScreen;
Begin
    Title('Screen and touch connector', 700, 10600);
    { the flex goes straight in from below: connector pin n carries screen pin n }
    Hook(Placed('J?', 31, 'J7', 2200, 10200),
        '1=P:GND;2=O:TP_INT;3=O:TP_RST;4=O:TP_SDA;5=O:TP_SCL;6=L:TP_VDD;7=P:GND;8=P:+3V3;9=P:+3V3;1' +
        '0=P:VSCR;11=L:VCI_EN_P;12=P:GND;14=O:SCR_RST;15=O:SCR_CS;16=O:SCR_D0;17=O:SCR_D1;18=O:SCR_' +
        'CLK;19=O:SCR_D3;20=O:SCR_D2;21=O:SCR_TE;22=P:GND;25=P:GND;26=P:GND;27=P:GND;28=P:GND;29=P:' +
        'GND;30=P:GND;31=P:GND');
    Title('Screen supply, 4.24 V', 6400, 10600);
    Hook(Placed('U?', 10, 'U10', 7600, 9900),
        '1=O:SCR_PWR_EN;2=P:GND;3=P:GND;4=L:VSCR_FB;6=P:VSCR;7=L:SW_B;8=P:GND;9=L:SW_A;10=P:VSYS');
    Hook(Placed('L?', 2, 'L1', 8000, 7800),
        '1=L:SW_A;2=L:SW_B');
    BigCap('C26', '10uF 10V', 10800, 10000, '1=P:VSYS;2=P:GND');
    BigCap('C27', '22uF 10V', 10800, 9500, '1=P:VSCR;2=P:GND');
    BigCap('C28', '22uF 10V', 10800, 9000, '1=P:VSCR;2=P:GND');
    Resistor('R30', '100k', 12600, 9200, 'L:SCR_PWR_EN', 'P:GND');
    Resistor('R31', '680k', 13400, 9200, 'P:VSCR', 'L:VSCR_FB');
    Resistor('R32', '91k', 14200, 9200, 'L:VSCR_FB', 'P:GND');
    Title('Touch pull-ups and screen options', 6400, 6700);
    Resistor('R28', '4.7k', 6800, 5200, 'P:+3V3', 'L:TP_SDA');
    Resistor('R29', '4.7k', 7600, 5200, 'P:+3V3', 'L:TP_SCL');
    Resistor('R37', '10k', 8400, 5200, 'P:+3V3', 'L:VCI_EN_P');
    Resistor('R38', '1k', 9200, 5200, 'L:VCI_EN_P', 'L:VCI_EN');
    Resistor('R39', '0R DNF', 10000, 5200, 'P:+3V3', 'L:TP_VDD');
    PortStub('VCI_EN', 9000, 4000);
    Capacitor('C47', '1uF', 12200, 5900, '1=L:TP_VDD;2=P:GND');
    Capacitor('C45', '1uF', 12200, 5400, '1=P:+3V3;2=P:GND');
    Capacitor('C46', '100nF', 12200, 4900, '1=P:+3V3;2=P:GND');
    Remark('R39: fit only if the seller says pin 6 needs 3.3 V fed in. The spec sheet calls it an output.', 6400, 3300);
End;

Procedure BuildPowerAndScreen;
Var Pads, OldPower : ISch_Document;
Begin
    LogLines := TStringList.Create;
    Nets := TStringList.Create;
    Pads := OpenSheet('Peripherals.SchDoc');
    OldPower := OpenSheet('Power.SchDoc');

    Sheet := OpenSheet('Power B3.SchDoc');
    If WireCount > 0 Then
    Begin
        ShowMessage('Power B3 is already wired. Nothing changed.');
        Exit;
    End;
    OldSheet := OldPower;
    PadSheet := Pads;
    SchServer.ProcessControl.PreProcess(Sheet, '');
    SetSize;
    WirePower;
    MakeSupplyPin('U6', '5');
    Touch('Power B3.SchDoc');

    Sheet := OpenSheet('Screen B3.SchDoc');
    SchServer.ProcessControl.PreProcess(Sheet, '');
    SetSize;
    WireScreen;
    Touch('Screen B3.SchDoc');

    Sheet := OpenSheet('Peripherals B3.SchDoc');
    SchServer.ProcessControl.PreProcess(Sheet, '');
    SetSize;
    Title('Motion sensor', 1600, 10500);
    Title('Vibration', 10600, 10500);
    Title('Speaker', 1600, 7300);
    Title('Buzzer', 8400, 7300);
    Title('Buttons', 1600, 3400);
    Remark('Fit R27 for a piezo buzzer, or D10 for a magnetic one. Not both.', 10600, 4500);
    Touch('Peripherals B3.SchDoc');

    Sheet := OpenSheet('MCU U575.SchDoc');
    SchServer.ProcessControl.PreProcess(Sheet, '');
    SetSize;
    Title('Microcontroller', 3300, 9000);
    Title('Supply capacitors', 11200, 9800);
    Title('Reset, boot and programming', 1600, 4200);
    Touch('MCU U575.SchDoc');
    Note('all done');
End;
