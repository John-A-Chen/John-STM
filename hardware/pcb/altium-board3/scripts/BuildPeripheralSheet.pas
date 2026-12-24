{ Desk Cube board 3: wires "Peripherals B3.SchDoc": motion, sound, vibration,
  buzzer and buttons. U4, U8, Q2 and D10 are placed on the sheet beforehand from
  Manufacturer Part Search. Peripherals.SchDoc is only read. Runs once. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    Sheet, OldSheet : ISch_Document;
    LogLines, Nets : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\BuildPeripheralSheet.log');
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
    If Result = Nil Then Note('FAILED to find ' + Des + ' on Peripherals.SchDoc');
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
    Result.Designator.Text := Des;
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

Function Pad(Des : String; X, Y : Integer) : ISch_Component;
Begin
    { J8 and J9 are new copies of the board 2 wire pad }
    If (Des = 'J8') Or (Des = 'J9') Then
    Begin
        Result := CopyFromOld('J3', X, Y);
        If Result <> Nil Then Result.Designator.Text := Des;
    End
    Else
        Result := CopyFromOld(Des, X, Y);
End;

Procedure BuildPeripheralSheet;
Var
    OldDoc, NewDoc : IServerDocument;
    Target : String;
Begin
    LogLines := TStringList.Create;
    Nets := TStringList.Create;
    Target := Base + 'Peripherals B3.SchDoc';

    OldDoc := Client.OpenDocument('SCH', Base + 'Peripherals.SchDoc');
    Client.ShowDocument(OldDoc);
    OldSheet := SchServer.GetCurrentSchDocument;

    NewDoc := Client.OpenDocument('SCH', Target);
    Client.ShowDocument(NewDoc);
    Sheet := SchServer.GetCurrentSchDocument;
    If WireCount > 0 Then
    Begin
        ShowMessage('That sheet is already wired. Nothing changed.');
        Exit;
    End;
    Sheet.SheetStyle := eSheetA3;
    SchServer.ProcessControl.PreProcess(Sheet, '');

    { motion }
    Hook(Placed('U?', 12, 'U4', 3000, 9800),
        '1=O:I2C_SCL;2=P:+3V3;3=P:GND;4=O:I2C_SDA;6=P:GND;7=P:GND;8=P:GND;9=P:+3V3;10=P:+3V3;12=O:ACC_INT');
    Capacitor('C11', '10uF', 7600, 9800, '1=P:+3V3;2=P:GND');
    Capacitor('C12', '100nF', 7600, 9300, '1=P:+3V3;2=P:GND');
    Capacitor('C13', '100nF', 7600, 8800, '1=P:+3V3;2=P:GND');
    Resistor('R24', '4.7k', 8900, 8900, 'P:+3V3', 'L:I2C_SCL');
    Resistor('R25', '4.7k', 9500, 8900, 'P:+3V3', 'L:I2C_SDA');

    { vibration }
    Hook(CopyFromOld('U2', 12000, 9600),
        '1=L:HAP_REG;2=O:I2C_SCL;3=O:I2C_SDA;4=P:GND;5=O:HAPTIC_EN;6=P:+3V3;7=L:HAP_P;8=P:GND;9=L:HAP_N;10=P:+3V3');
    Capacitor('C7', '1uF', 14400, 9800, '1=L:HAP_REG;2=P:GND');
    Capacitor('C10', '1uF', 14400, 9200, '1=P:+3V3;2=P:GND');
    Hook(Pad('J5', 14400, 8500), '1=L:HAP_P');
    Hook(Pad('J6', 14400, 7300), '1=L:HAP_N');

    { speaker }
    Hook(Placed('U?', 8, 'U8', 3000, 6600),
        '1=O:SPK_EN;3=L:SPK_INP;4=L:SPK_INN;5=L:SPK_OUTP;6=P:VSYS;7=P:GND;8=L:SPK_OUTN');
    Capacitor('C23', '100nF', 2500, 5200, '1=O:SPK_AUDIO;2=L:SPK_INP');
    Capacitor('C24', '100nF', 2500, 4600, '1=L:SPK_INN;2=P:GND');
    Resistor('R26', '100k', 4600, 4600, 'L:SPK_EN', 'P:GND');
    Capacitor('C21', '1uF', 6200, 6600, '1=P:VSYS;2=P:GND');
    Capacitor('C22', '10uF', 6200, 6000, '1=P:VSYS;2=P:GND');
    Hook(Pad('J8', 6200, 5200), '1=L:SPK_OUTP');
    Hook(Pad('J9', 6200, 4600), '1=L:SPK_OUTN');

    { buzzer }
    Resistor('R7', '1k', 9000, 5600, 'L:BUZZER_EN', 'L:BUZZ_G');
    PortStub('BUZZER_EN', 8400, 6600);
    Resistor('R8', '100k', 9800, 5600, 'L:BUZZ_G', 'P:GND');
    Hook(Placed('Q?', 3, 'Q2', 10800, 6200), '1=L:BUZZ_G;2=P:GND;3=L:BUZZ_N');
    Resistor('R27', '1k DNF', 12400, 5600, 'P:+3V3', 'L:BUZZ_N');
    Hook(Placed('D?', 2, 'D10', 13200, 5900), '1=L:BUZZ_N;2=P:+3V3');
    Hook(Pad('J3', 14600, 6600), '1=P:+3V3');
    Hook(Pad('J4', 14600, 5900), '1=L:BUZZ_N');

    { buttons }
    Hook(CopyFromOld('SW3', 2200, 2600), '1=P:+3V3;2=O:BTN_1;3=L:BTN_1;4=L:BTN_1');
    Resistor('R5', '10k', 4400, 2000, 'L:BTN_1', 'P:GND');
    Hook(CopyFromOld('SW4', 7000, 2600), '1=P:+3V3;2=O:BTN_2;3=L:BTN_2;4=L:BTN_2');
    Resistor('R9', '10k', 9200, 2000, 'L:BTN_2', 'P:GND');
    Hook(CopyFromOld('SW5', 11800, 2600), '1=P:+3V3;2=O:BTN_3;3=L:BTN_3;4=L:BTN_3');
    Resistor('R10', '10k', 14000, 2000, 'L:BTN_3', 'P:GND');

    SchServer.ProcessControl.PostProcess(Sheet, '');
    Sheet.GraphicallyInvalidate;
    Note('done');
End;
