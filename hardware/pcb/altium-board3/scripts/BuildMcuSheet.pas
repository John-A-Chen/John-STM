{ Desk Cube board 3: draws a new microcontroller sheet, "MCU U575.SchDoc".
  Pin map from docs/wiring.html. MCU.SchDoc is only read (buttons, header,
  bead and boot resistor are copied from it). Refuses to overwrite a sheet. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    Sheet, OldSheet : ISch_Document;
    LogLines, Nets : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\BuildMcuSheet.log');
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
    If Result = Nil Then Note('FAILED to find ' + Des + ' on MCU.SchDoc');
End;

Procedure Two(Comp : ISch_Component; N1, N2 : String);
Begin
    If Comp = Nil Then Exit;
    Nets.Clear;
    Nets.Add('1=' + N1);
    Nets.Add('2=' + N2);
    Connect(Comp, 300);
End;

Procedure Capacitor(Des, Value : String; Y : Integer; N1 : String);
Begin
    Two(PlaceFromLib('Student_Schlib_41070.SchLib', 'C_0603', Des, Value, 11900, Y), N1, 'P:GND');
End;

Procedure MapMcu;
Begin
    Nets.Clear;
    Nets.Add('1=L:+3V3');          Nets.Add('2=O:DOCK_N');
    Nets.Add('5=O:VCI_EN');        Nets.Add('6=O:SCR_PWR_EN');
    Nets.Add('7=L:NRST');          Nets.Add('8=L:GND');
    Nets.Add('9=L:+3V3A');         Nets.Add('10=O:ADC_BAT');
    Nets.Add('11=O:ADC_BAT_EN');   Nets.Add('12=O:SCR_RST');
    Nets.Add('13=O:SCR_TE');       Nets.Add('14=O:SCR_CS');
    Nets.Add('15=O:SPK_AUDIO');    Nets.Add('16=O:SCR_D3');
    Nets.Add('17=O:SCR_D2');       Nets.Add('18=O:SCR_D1');
    Nets.Add('19=O:SCR_D0');       Nets.Add('20=O:SPK_EN');
    Nets.Add('21=O:SCR_CLK');      Nets.Add('22=L:VCAP');
    Nets.Add('23=L:GND');          Nets.Add('24=L:+3V3');
    Nets.Add('25=O:TP_INT');       Nets.Add('26=O:TP_SCL');
    Nets.Add('27=O:TP_SDA');       Nets.Add('29=O:BTN_1');
    Nets.Add('30=O:BTN_2');        Nets.Add('31=O:BTN_3');
    Nets.Add('32=O:ACC_INT');      Nets.Add('33=O:TP_RST');
    Nets.Add('34=L:SWDIO');        Nets.Add('35=L:GND');
    Nets.Add('36=L:+3V3');         Nets.Add('37=L:SWCLK');
    Nets.Add('40=O:CHG_STAT1');    Nets.Add('41=O:CHG_STAT2');
    Nets.Add('42=O:I2C_SCL');      Nets.Add('43=O:I2C_SDA');
    Nets.Add('44=L:BOOT0');        Nets.Add('45=O:BUZZER_EN');
    Nets.Add('46=O:HAPTIC_EN');    Nets.Add('47=L:GND');
    Nets.Add('48=L:+3V3');
End;

Procedure BuildMcuSheet;
Var
    Project : IProject;
    OldDoc, NewDoc : IServerDocument;
    Comp : ISch_Component;
    Target : String;
    I : Integer;
Begin
    LogLines := TStringList.Create;
    Nets := TStringList.Create;
    Target := Base + 'MCU U575.SchDoc';
    If FileExists(Target) Then
    Begin
        ShowMessage('MCU U575.SchDoc already exists. Nothing changed.');
        Exit;
    End;
    Project := Nil;
    For I := 0 To GetWorkspace.DM_ProjectCount - 1 Do
        If Pos('Desk Cube Board 3.PrjPcb', GetWorkspace.DM_Projects(I).DM_ProjectFileName) > 0 Then
            Project := GetWorkspace.DM_Projects(I);
    If Project = Nil Then
    Begin
        ShowMessage('Open Desk Cube Board 3 first. Nothing changed.');
        Exit;
    End;

    OldDoc := Client.OpenDocument('SCH', Base + 'MCU.SchDoc');
    Client.ShowDocument(OldDoc);
    OldSheet := SchServer.GetCurrentSchDocument;
    Note('old sheet open');

    NewDoc := CreateNewDocumentFromDocumentKind('SCH');
    Client.ShowDocument(NewDoc);
    Sheet := SchServer.GetCurrentSchDocument;
    Sheet.SheetStyle := eSheetA3;
    Note('new sheet created');

    SchServer.ProcessControl.PreProcess(Sheet, '');

    Comp := PlaceFromLib('STM32U575CIT6.SchLib', 'STM32U575CIT6', 'U1', '', 5200, 8200);
    If Comp <> Nil Then
    Begin
        MapMcu;
        Connect(Comp, 800);
    End;

    Capacitor('C2', '100nF', 9200, 'P:+3V3');
    Capacitor('C4', '100nF', 8600, 'P:+3V3');
    Capacitor('C6', '100nF', 8000, 'P:+3V3');
    Capacitor('C8', '100nF', 7400, 'P:+3V3');
    Capacitor('C9', '10uF', 6800, 'P:+3V3');
    Capacitor('C1', '1uF', 6000, 'P:+3V3A');
    Capacitor('C3', '100nF', 5400, 'P:+3V3A');
    Capacitor('C25', '4.7uF 10V', 4600, 'L:VCAP');
    Capacitor('C5', '100nF', 3800, 'L:NRST');

    Two(CopyFromOld('FB1', 2000, 3000), 'P:+3V3', 'P:+3V3A');
    Two(CopyFromOld('SW1', 4500, 3000), 'L:NRST', 'P:GND');
    Two(CopyFromOld('SW2', 7000, 3000), 'L:BOOT0', 'P:+3V3');
    Two(CopyFromOld('R2', 9000, 2600), 'L:BOOT0', 'P:GND');

    Comp := CopyFromOld('P1', 11500, 2400);
    If Comp <> Nil Then
    Begin
        Nets.Clear;
        Nets.Add('1=P:+3V3');   Nets.Add('2=L:SWDIO');
        Nets.Add('3=L:SWCLK');  Nets.Add('4=L:NRST');
        Nets.Add('5=P:GND');
        Connect(Comp, 500);
    End;

    SchServer.ProcessControl.PostProcess(Sheet, '');
    Sheet.GraphicallyInvalidate;

    NewDoc.DoSafeChangeFileNameAndSave(Target, 'SCH');
    Project.DM_AddSourceDocument(Target);
    Project.DM_AddSourceDocument(Base + 'libraries\STM32U575CIT6.SchLib');
    Project.DM_AddSourceDocument(Base + 'libraries\STM32U575CIT6.PcbLib');
    Project.DM_AddSourceDocument(Base + 'libraries\Student_Schlib_41070.SchLib');
    Project.DM_AddSourceDocument(Base + 'libraries\Student_PcbLib_41070.PcbLib');
    Note('saved and added to project');
End;
