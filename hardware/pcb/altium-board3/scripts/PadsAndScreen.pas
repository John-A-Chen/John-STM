{ Desk Cube board 3: swaps the ST-Link header for five solder pads and wires
  the screen connector straight through (connector pin n = screen pin n),
  because the flex now goes straight in from below. Runs once. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    Sheet, OldSheet, PadSheet : ISch_Document;
    LogLines, Nets : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\PadsAndScreen.log');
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


Procedure Announce(FileName : String);
Var D : IServerDocument;
Begin
    SchServer.ProcessControl.PostProcess(Sheet, '');
    Sheet.GraphicallyInvalidate;
    D := Client.GetDocumentByPath(Base + FileName);
    If D <> Nil Then D.Modified := True;
End;

Procedure DropObject(O : ISch_GraphicalObject);
Begin
    Sheet.RemoveSchObject(O);
    SchServer.RobotManager.SendMessage(Sheet.I_ObjectAddress, c_BroadCast,
        SCHM_PrimitiveRegistration, O.I_ObjectAddress);
End;

Function OpenSheet(FileName : String) : Boolean;
Begin
    Client.ShowDocument(Client.OpenDocument('SCH', Base + FileName));
    Sheet := SchServer.GetSchDocumentByPath(Base + FileName);
    Result := Sheet <> Nil;
    If Not Result Then Note('FAILED to open ' + FileName);
End;

{ takes wires, labels, ports and power marks out of one area, in mils }
Procedure ClearArea(X1, Y1, X2, Y2 : Integer);
Var It : ISch_Iterator; O : ISch_GraphicalObject; L : TInterfaceList; I, X, Y : Integer;
Begin
    L := TInterfaceList.Create;
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eWire, eNetLabel, ePort, ePowerObject, eNoERC));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        X := CoordToMils(O.Location.X); Y := CoordToMils(O.Location.Y);
        If O.ObjectId = eWire Then
        Begin
            X := CoordToMils(O.Vertex[1].X); Y := CoordToMils(O.Vertex[1].Y);
        End;
        If (X > X1) And (X < X2) And (Y > Y1) And (Y < Y2) Then L.Add(O);
        O := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
    Note('removing ' + IntToStr(L.Count));
    For I := 0 To L.Count - 1 Do DropObject(L.Items[I]);
End;

Procedure SwdPad(Des, Value : String; X : Integer; Net : String);
Begin
    Hook(PlaceFromLib('Student_Schlib_41070.SchLib', 'TP SMD', Des, Value, X, 2000), '1=' + Net);
End;

Procedure PadsAndScreen;
Var It : ISch_Iterator; O, Old : ISch_GraphicalObject;
Begin
    LogLines := TStringList.Create;
    Nets := TStringList.Create;

    If Not OpenSheet('MCU U575.SchDoc') Then Exit;
    Old := Nil;
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        If O.Designator.Text = 'P1' Then Old := O;
        O := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
    If Old = Nil Then
    Begin
        Note('FAILED: P1 is not there, stopping before any change');
        Exit;
    End;
    SchServer.ProcessControl.PreProcess(Sheet, '');
    ClearArea(4150, 1250, 4750, 1750);
    DropObject(Old);
    SwdPad('TP10', '+3V3', 4300, 'P:+3V3');
    SwdPad('TP11', 'SWDIO', 5000, 'L:SWDIO');
    SwdPad('TP12', 'SWCLK', 5700, 'L:SWCLK');
    SwdPad('TP13', 'NRST', 6400, 'L:NRST');
    SwdPad('TP14', 'GND', 7100, 'P:GND');
    Announce('MCU U575.SchDoc');
    Note('ST-Link pads done');

    If Not OpenSheet('Screen B3.SchDoc') Then Exit;
    Old := Nil;
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eLabel));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        If Copy(O.Text, 1, 8) = 'J7 pin n' Then Old := O;
        O := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
    SchServer.ProcessControl.PreProcess(Sheet, '');
    If Old <> Nil Then DropObject(Old);
    ClearArea(2150, 4100, 4400, 10350);
    Hook(Placed('J7', 31, 'J7', 2200, 10200),
        '1=P:GND;2=O:TP_INT;3=O:TP_RST;4=O:TP_SDA;5=O:TP_SCL;6=L:TP_VDD;7=P:GND;8=P:+3V3;9=P:+3V3;1' +
        '0=P:VSCR;11=L:VCI_EN_P;12=P:GND;14=O:SCR_RST;15=O:SCR_CS;16=O:SCR_D0;17=O:SCR_D1;18=O:SCR_' +
        'CLK;19=O:SCR_D3;20=O:SCR_D2;21=O:SCR_TE;22=P:GND;25=P:GND;26=P:GND;27=P:GND;28=P:GND;29=P:' +
        'GND;30=P:GND;31=P:GND');
    Remark('J7 pin n carries screen pin n: the flex goes straight in from below.', 700, 3800);
    Announce('Screen B3.SchDoc');
    Note('all done');
End;
