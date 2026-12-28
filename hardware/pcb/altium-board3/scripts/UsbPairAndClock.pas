{ Desk Cube board 3, schematics.
  1. Makes the two USB data lines a differential pair. Altium pairs nets that end in _P and _N.
  2. Adds the RV-3028-C7 clock chip, with its own crystal, to the peripherals sheet.
  Then use Design, Import Changes on the board, and run UpdateBoard. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';
    ChipName = 'RV-3028-C7';

Var
    Sheet : ISch_Document;
    LogLines : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\UsbPairAndClock.log');
End;

{ sheet units: 1 is 10 mil }
Function M(V : Integer) : TCoord;
Begin
    Result := MilsToCoord(V * 10);
End;

Procedure Put(Obj : ISch_GraphicalObject);
Begin
    Sheet.RegisterSchObjectInContainer(Obj);
    SchServer.RobotManager.SendMessage(Sheet.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, Obj.I_ObjectAddress);
End;

Procedure OpenSheet(Name : String);
Begin
    Client.ShowDocument(Client.OpenDocument('SCH', Base + Name));
    Sheet := SchServer.GetSchDocumentByPath(Base + Name);
    If Sheet = Nil Then Note('FAILED: ' + Name + ' is not open');
End;

Procedure Changed(Name : String);
Var D : IServerDocument;
Begin
    Sheet.GraphicallyInvalidate;
    D := Client.GetDocumentByPath(Base + Name);
    If D <> Nil Then D.Modified := True;
End;

{ ---- the USB pair }

Function RenameLabels(Was, Becomes : String) : Integer;
Var It : ISch_Iterator; O : ISch_NetLabel;
Begin
    Result := 0;
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eNetLabel));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        If O.Text = Was Then
        Begin
            SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_BeginModify, c_NoEventData);
            O.Text := Becomes;
            SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_EndModify, c_NoEventData);
            Result := Result + 1;
        End;
        O := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
End;

Procedure PairMark(X, Y : Integer);
Var O : ISch_ParameterSet; Q : ISch_Parameter;
Begin
    O := SchServer.SchObjectFactory(eParameterSet, eCreate_Default);
    O.Location := Point(M(X), M(Y));
    O.Orientation := eRotate90;
    O.Name := 'DIFFPAIR';
    Q := SchServer.SchObjectFactory(eParameter, eCreate_Default);
    Q.Name := 'DifferentialPair';
    Q.Text := 'True';
    Q.IsHidden := True;
    Q.Location := Point(M(X), M(Y));
    O.AddSchObject(Q);
    Put(O);
End;

Procedure UsbPair;
Var P, N : Integer;
Begin
    OpenSheet('MCU U575.SchDoc');
    If Sheet = Nil Then Exit;
    SchServer.ProcessControl.PreProcess(Sheet, '');
    P := RenameLabels('USB_DP', 'USB_D_P');
    N := RenameLabels('USB_DM', 'USB_D_N');
    Note('labels renamed: ' + IntToStr(P) + ' and ' + IntToStr(N));
    If P + N > 0 Then
    Begin
        PairMark(330, 290);
        PairMark(330, 270);
        Note('pair marks added');
    End;
    SchServer.ProcessControl.PostProcess(Sheet, '');
    Changed('MCU U575.SchDoc');
End;

{ ---- the clock chip }

Procedure W(X1, Y1, X2, Y2 : Integer);
Var O : ISch_Wire;
Begin
    O := SchServer.SchObjectFactory(eWire, eCreate_GlobalCopy);
    O.Location := Point(M(X1), M(Y1));
    O.InsertVertex := 1; O.SetState_Vertex(1, Point(M(X1), M(Y1)));
    O.InsertVertex := 2; O.SetState_Vertex(2, Point(M(X2), M(Y2)));
    Put(O);
End;

Procedure L(S : String; X, Y : Integer);
Var O : ISch_NetLabel;
Begin
    O := SchServer.SchObjectFactory(eNetLabel, eCreate_GlobalCopy);
    O.Location := Point(M(X), M(Y));
    O.Text := S;
    Put(O);
End;

Procedure Supply(S : String; X, Y, Up : Integer);
Var O : ISch_PowerObject;
Begin
    O := SchServer.SchObjectFactory(ePowerObject, eCreate_GlobalCopy);
    O.Location := Point(M(X), M(Y));
    If Up = 1 Then
    Begin
        O.Orientation := eRotate90;
        O.Style := ePowerBar;
    End
    Else
    Begin
        O.Orientation := eRotate270;
        O.Style := ePowerGndPower;
    End;
    O.Text := S;
    O.ShowNetName := True;
    Put(O);
End;

{ box whose right end sits at X }
Procedure PortBox(S : String; X, Y, Wide : Integer);
Var O : ISch_Port;
Begin
    O := SchServer.SchObjectFactory(ePort, eCreate_GlobalCopy);
    O.Location := Point(M(X - Wide), M(Y));
    O.Style := ePortLeftRight;
    O.IOType := ePortBidirectional;
    O.Alignment := eHorizontalCentreAlign;
    O.Width := M(Wide);
    O.Name := S;
    Put(O);
End;

Procedure Cross(X, Y : Integer);
Var O : ISch_NoERC;
Begin
    O := SchServer.SchObjectFactory(eNoERC, eCreate_GlobalCopy);
    O.Location := Point(M(X), M(Y));
    Put(O);
End;

Function Find(Des : String) : ISch_Component;
Var It : ISch_Iterator; C : ISch_Component;
Begin
    Result := Nil;
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent));
    C := It.FirstSchObject;
    While C <> Nil Do
    Begin
        If C.Designator.Text = Des Then Result := C;
        C := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
End;

{ a copy of a part that's already on the sheet, so it keeps its footprint }
Procedure CopyPart(Des, Fresh : String; DX, DY : Integer);
Var A, O : ISch_Component;
Begin
    A := Find(Des);
    If A = Nil Then
    Begin
        Note('FAILED: no ' + Des);
        Exit;
    End;
    O := A.Replicate;
    O.UniqueId := GetWorkspace.DM_GenerateUniqueID;
    O.Designator.Text := Fresh;
    Put(O);
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_BeginModify, c_NoEventData);
    O.MoveByXY(M(DX), M(DY));
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_EndModify, c_NoEventData);
    Note(Fresh + ' copied from ' + Des + ', ID ' + O.UniqueId);
End;

Procedure Leg(O : ISch_Component; Des, Name : String; X, Y, Right, Kind : Integer);
Var Q : ISch_Pin;
Begin
    Q := SchServer.SchObjectFactory(ePin, eCreate_Default);
    Q.Designator := Des;
    Q.Name := Name;
    Q.PinLength := MilsToCoord(200);
    If Kind = 0 Then Q.Electrical := eElectricPassive;
    If Kind = 1 Then Q.Electrical := eElectricPower;
    If Kind = 2 Then Q.Electrical := eElectricIO;
    Q.ShowName := True;
    Q.ShowDesignator := True;
    Q.OwnerPartId := 1;
    Q.OwnerPartDisplayMode := 0;
    Q.Location := Point(M(X), M(Y));
    If Right = 1 Then Q.Orientation := eRotate0 Else Q.Orientation := eRotate180;
    O.AddSchObject(Q);
End;

Procedure Detail(O : ISch_Component; Name, Value : String);
Var Q : ISch_Parameter;
Begin
    Q := SchServer.SchObjectFactory(eParameter, eCreate_Default);
    Q.Name := Name;
    Q.Text := Value;
    Q.IsHidden := True;
    O.AddSchObject(Q);
End;

{ drawn around its lower left corner }
Procedure Chip(X, Y : Integer);
Var O : ISch_Component; Q : ISch_Rectangle; F : ISch_Implementation;
Begin
    O := SchServer.SchObjectFactory(eSchComponent, eCreate_Default);
    O.Location := Point(0, 0);
    O.CurrentPartID := 1;
    O.DisplayMode := 0;
    O.LibReference := ChipName;
    O.ComponentDescription := 'Real-time clock with built-in 32.768 kHz crystal, I2C';
    O.Designator.Text := 'U11';
    O.Comment.Text := ChipName;
    Q := SchServer.SchObjectFactory(eRectangle, eCreate_Default);
    Q.Location := Point(0, 0);
    Q.Corner := Point(M(70), M(140));
    Q.Color := $000080;
    Q.AreaColor := $B0FFFF;
    Q.IsSolid := True;
    Q.LineWidth := eSmall;
    Q.OwnerPartId := 1;
    Q.OwnerPartDisplayMode := 0;
    O.AddSchObject(Q);
    Leg(O, '7', 'VDD', 0, 120, 0, 1);
    Leg(O, '3', 'SCL', 0, 50, 0, 2);
    Leg(O, '4', 'SDA', 0, 40, 0, 2);
    Leg(O, '6', 'VBK', 0, 20, 0, 0);
    Leg(O, '1', 'CLKO', 70, 120, 1, 0);
    Leg(O, '2', 'INT', 70, 110, 1, 0);
    Leg(O, '8', 'EVI', 70, 40, 1, 0);
    Leg(O, '5', 'VSS', 70, 20, 1, 1);
    Detail(O, 'Manufacturer', 'Micro Crystal');
    Detail(O, 'Manufacturer Part Number', 'RV-3028-C7 32.768kHz 1ppm TA QC');
    F := O.AddSchImplementation;
    F.ModelName := ChipName;
    F.ModelType := 'PCBLIB';
    F.AddDataFileLink(ChipName, '', 'PCBLib');
    F.IsCurrent := True;
    Sheet.RegisterSchObjectInContainer(O);
    SchServer.RobotManager.SendMessage(Sheet.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, O.I_ObjectAddress);
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_BeginModify, c_NoEventData);
    O.UniqueId := GetWorkspace.DM_GenerateUniqueID;
    O.MoveToXY(M(X), M(Y));
    O.Designator.Autoposition := True;
    O.Comment.Autoposition := True;
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_EndModify, c_NoEventData);
    Note('U11 drawn, ID ' + O.UniqueId);
End;

{ U11 above its box, clear of the pin names }
Procedure NameAbove;
Var O : ISch_Component;
Begin
    O := Find('U11');
    If O = Nil Then Exit;
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_BeginModify, c_NoEventData);
    O.Designator.Autoposition := False;
    O.Designator.MoveToXY(M(1420), M(1062));
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_EndModify, c_NoEventData);
End;

Procedure Heading(S : String; X, Y, Size : Integer);
Var O : ISch_Label;
Begin
    O := SchServer.SchObjectFactory(eLabel, eCreate_GlobalCopy);
    O.Location := Point(M(X), M(Y));
    O.FontId := SchServer.FontManager.GetFontID(Size, 0, False, False, Size > 12, False, 'Arial');
    O.Text := S;
    Put(O);
End;

Procedure Divider(X1, Y1, X2, Y2 : Integer);
Var O : ISch_Line;
Begin
    O := SchServer.SchObjectFactory(eLine, eCreate_GlobalCopy);
    O.Location := Point(M(X1), M(Y1));
    O.Corner := Point(M(X2), M(Y2));
    O.LineWidth := eMedium;
    O.Color := 0;
    Put(O);
End;

Procedure ClockChip;
Begin
    OpenSheet('Peripherals B3.SchDoc');
    If Sheet = Nil Then Exit;
    If Find('U11') <> Nil Then
    Begin
        Note('clock chip already there');
        Exit;
    End;
    SchServer.ProcessControl.PreProcess(Sheet, '');
    Divider(1290, 1100, 1290, 780);
    Heading('Clock', 1310, 1080, 16);
    Chip(1420, 920);
    NameAbove;
    CopyPart('C12', 'C55', 1170, 40);
    CopyPart('R10', 'R40', 220, 700);
    { supply and its capacitor }
    Supply('+3V3', 1310, 1050, 1);
    W(1310, 1050, 1310, 1040);
    W(1310, 1040, 1340, 1040);
    W(1340, 1040, 1400, 1040);
    Supply('GND', 1340, 1010, 0);
    { shared bus }
    PortBox('I2C_SCL', 1360, 970, 60);
    W(1360, 970, 1400, 970);
    L('I2C_SCL', 1364, 970);
    PortBox('I2C_SDA', 1360, 960, 60);
    W(1360, 960, 1400, 960);
    L('I2C_SDA', 1364, 960);
    { no backup supply, so the maker says tie it low through 10k }
    W(1400, 940, 1380, 940);
    W(1380, 940, 1380, 920);
    L('RTC_VBK', 1380, 930);
    Supply('GND', 1380, 870, 0);
    { unused outputs and the spare input }
    Cross(1510, 1040);
    Cross(1510, 1030);
    W(1510, 960, 1520, 960);
    W(1520, 960, 1520, 940);
    W(1510, 940, 1520, 940);
    W(1520, 940, 1520, 920);
    Supply('GND', 1520, 920, 0);
    Heading('Keeps time to about 1 ppm.', 1310, 820, 10);
    SchServer.ProcessControl.PostProcess(Sheet, '');
    Changed('Peripherals B3.SchDoc');
    Note('clock block drawn');
End;

{ ---- footprint: eight 0.5 x 0.8 mm pads, 0.9 mm apart, from the maker's drawing }

Procedure FlatPad(C : IPCB_Component; Name : String; X, Y : Double);
Var P : IPCB_Pad;
Begin
    P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
    P.Mode := ePadMode_Simple;
    P.Layer := eTopLayer;
    P.X := MMsToCoord(X);
    P.Y := MMsToCoord(Y);
    P.TopXSize := MMsToCoord(0.5);
    P.TopYSize := MMsToCoord(0.8);
    P.TopShape := eRectangular;
    P.HoleSize := 0;
    P.Name := Name;
    C.AddPCBObject(P);
End;

Procedure Mark(C : IPCB_Component; X1, Y1, X2, Y2, Wide : Double);
Var T : IPCB_Track;
Begin
    T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    T.Layer := eTopOverlay;
    T.X1 := MMsToCoord(X1); T.Y1 := MMsToCoord(Y1);
    T.X2 := MMsToCoord(X2); T.Y2 := MMsToCoord(Y2);
    T.Width := MMsToCoord(Wide);
    C.AddPCBObject(T);
End;

Procedure ChipFootprint;
Var D : IServerDocument; Lib : IPCB_Library; C : IPCB_LibComponent; Prj : IProject; I : Integer; F : String;
Begin
    F := Base + 'libraries\' + ChipName + '.PcbLib';
    If FileExists(F) Then
    Begin
        Note('footprint already there');
        Exit;
    End;
    D := Client.OpenNewDocument('PCBLIB', ChipName + '.PcbLib', ChipName + '.PcbLib', False);
    Client.ShowDocument(D);
    Lib := PCBServer.GetCurrentPCBLibrary;
    If Lib = Nil Then
    Begin
        Note('FAILED: no library');
        Exit;
    End;
    C := PCBServer.CreatePCBLibComp;
    C.Name := ChipName;
    C.Description := 'Micro Crystal RV-3028-C7, 3.2 x 1.5 mm';
    Lib.RegisterComponent(C);
    PCBServer.PreProcess;
    For I := 1 To 4 Do FlatPad(C, IntToStr(I), -1.35 + 0.9 * (I - 1), -0.6);
    For I := 5 To 8 Do FlatPad(C, IntToStr(I), 1.35 - 0.9 * (I - 5), 0.6);
    Mark(C, -1.85, -0.28, -1.85, 0.28, 0.15);
    Mark(C, 1.85, -0.28, 1.85, 0.28, 0.15);
    Mark(C, -1.95, -0.75, -1.95, -0.75, 0.3);
    PCBServer.PostProcess;
    Lib.CurrentComponent := C;
    Lib.Board.ViewManager_FullUpdate;
    D.SetFileName(F);
    D.Modified := True;
    D.DoFileSave('PCBLIB');
    Prj := GetWorkspace.DM_GetProjectFromPath(Base + 'Desk Cube Board 3.PrjPcb');
    If Prj = Nil Then Note('FAILED: board project is not open')
    Else Prj.DM_AddSourceDocument(F);
    Note('footprint made');
End;

{ for a sheet drawn before the label was put on its wire }
Procedure TidyClock;
Var It : ISch_Iterator; O : ISch_NetLabel;
Begin
    LogLines := TStringList.Create;
    OpenSheet('Peripherals B3.SchDoc');
    If Sheet = Nil Then Exit;
    SchServer.ProcessControl.PreProcess(Sheet, '');
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eNetLabel));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        If O.Text = 'RTC_VBK' Then
        Begin
            SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_BeginModify, c_NoEventData);
            O.MoveToXY(M(1380), M(930));
            SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_EndModify, c_NoEventData);
            Note('label on its wire');
        End;
        O := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
    NameAbove;
    SchServer.ProcessControl.PostProcess(Sheet, '');
    Changed('Peripherals B3.SchDoc');
    Note('clock tidied');
End;

Procedure UsbPairAndClock;
Begin
    LogLines := TStringList.Create;
    UsbPair;
    ChipFootprint;
    ClockChip;
    Note('done');
End;
