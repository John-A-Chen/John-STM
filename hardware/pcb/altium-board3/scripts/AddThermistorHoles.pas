{ Desk Cube board 3: swaps R20 for a battery thermistor on leads and covers the vias.
  A solder mask rule covers every via, including any added later. Run it twice:
  1. It makes the two-hole footprint, redraws R20 on the Power B3 sheet without the old
     library part, and takes the old R20 off the board.
     Then use Design, Import Changes, and tick only the R20 lines. That adds the new R20.
  2. Run it again. It puts the holes on the back, below the drawing and beside the battery
     plug, then joins them up and pours the ground. }

Const
    HBase = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';
    HName = 'NTC leads 2 mm';
    HLib = 'Thermistor.PcbLib';
    HText = 'Thermistor 10k, B 3435, bead on 100 mm leads';
    HId = 'SMQMXXWU';

Var
    HS : ISch_Document;
    HB : IPCB_Board;
    HL : TStringList;
    HX, HY : TCoord;

Procedure HNote(S : String);
Begin
    HL.Add(S);
    HL.SaveToFile(HBase + 'scripts\AddThermistorHoles.log');
End;

{ ---- footprint: two 0.7 mm holes in 1.3 mm pads, 2 mm apart }

Function HolePad(Name : String; X : Double) : IPCB_Pad;
Begin
    Result := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
    Result.Mode := ePadMode_Simple;
    Result.Layer := eMultiLayer;
    Result.X := HX + MMsToCoord(X);
    Result.Y := HY;
    Result.TopXSize := MMsToCoord(1.3);
    Result.TopYSize := MMsToCoord(1.3);
    Result.TopShape := eRounded;
    Result.HoleSize := MMsToCoord(0.7);
    Result.Plated := True;
    Result.Name := Name;
End;

Function SilkLine(X1, Y1, X2, Y2 : Double) : IPCB_Track;
Begin
    Result := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    Result.Layer := eTopOverlay;
    Result.X1 := HX + MMsToCoord(X1); Result.Y1 := HY + MMsToCoord(Y1);
    Result.X2 := HX + MMsToCoord(X2); Result.Y2 := HY + MMsToCoord(Y2);
    Result.Width := MMsToCoord(0.12);
End;

Procedure FillFootprint(C : IPCB_Component);
Begin
    C.AddPCBObject(HolePad('1', -1));
    C.AddPCBObject(HolePad('2', 1));
    C.AddPCBObject(SilkLine(-1.9, -0.9, 1.9, -0.9));
    C.AddPCBObject(SilkLine(1.9, -0.9, 1.9, 0.9));
    C.AddPCBObject(SilkLine(1.9, 0.9, -1.9, 0.9));
    C.AddPCBObject(SilkLine(-1.9, 0.9, -1.9, -0.9));
End;

Procedure MakeLibrary;
Var D : IServerDocument; Lib : IPCB_Library; C : IPCB_LibComponent; W : IWorkspace; Prj : IProject;
Begin
    If FileExists(HBase + 'libraries\' + HLib) Then
    Begin
        HNote('footprint library already there');
        Exit;
    End;
    D := Client.OpenNewDocument('PCBLIB', HLib, HLib, False);
    Client.ShowDocument(D);
    Lib := PCBServer.GetCurrentPCBLibrary;
    If Lib = Nil Then
    Begin
        HNote('FAILED: no library');
        Exit;
    End;
    HX := 0; HY := 0;
    C := PCBServer.CreatePCBLibComp;
    C.Name := HName;
    C.Description := 'Two 0.7 mm holes, 2 mm apart, for a thermistor on leads';
    Lib.RegisterComponent(C);
    PCBServer.PreProcess;
    FillFootprint(C);
    PCBServer.PostProcess;
    Lib.CurrentComponent := C;
    Lib.Board.ViewManager_FullUpdate;
    D.SetFileName(HBase + 'libraries\' + HLib);
    D.Modified := True;
    D.DoFileSave('PCBLIB');
    HNote('footprint made');
    W := GetWorkspace;
    Prj := W.DM_GetProjectFromPath(HBase + 'Desk Cube Board 3.PrjPcb');
    If Prj = Nil Then HNote('FAILED: board project is not open')
    Else
    Begin
        Prj.DM_AddSourceDocument(HBase + 'libraries\' + HLib);
        HNote('library added to the project');
    End;
End;

{ ---- sheet }

Procedure Stroke(O : ISch_Component; X1, Y1, X2, Y2 : Integer);
Var Q : ISch_Line;
Begin
    Q := SchServer.SchObjectFactory(eLine, eCreate_Default);
    Q.Location := Point(MilsToCoord(X1 * 10), MilsToCoord(Y1 * 10));
    Q.Corner := Point(MilsToCoord(X2 * 10), MilsToCoord(Y2 * 10));
    Q.LineWidth := eSmall;
    Q.Color := $FF0000;
    Q.OwnerPartId := 1;
    Q.OwnerPartDisplayMode := 0;
    O.AddSchObject(Q);
End;

Procedure Leg(O : ISch_Component; Des : String; X, Right : Integer);
Var Q : ISch_Pin;
Begin
    Q := SchServer.SchObjectFactory(ePin, eCreate_Default);
    Q.Designator := Des;
    Q.Name := Des;
    Q.PinLength := MilsToCoord(200);
    Q.Electrical := eElectricPassive;
    Q.ShowName := False;
    Q.ShowDesignator := False;
    Q.OwnerPartId := 1;
    Q.OwnerPartDisplayMode := 0;
    Q.Location := Point(MilsToCoord(X * 10), 0);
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

Procedure SwapOnSheet;
Var It : ISch_Iterator; O, Old : ISch_Component; F : ISch_Implementation; D : IServerDocument;
Begin
    Client.ShowDocument(Client.OpenDocument('SCH', HBase + 'Power B3.SchDoc'));
    HS := SchServer.GetSchDocumentByPath(HBase + 'Power B3.SchDoc');
    If HS = Nil Then
    Begin
        HNote('FAILED: sheet not open');
        Exit;
    End;
    Old := Nil;
    It := HS.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        If O.Designator.Text = 'R20' Then Old := O;
        O := It.NextSchObject;
    End;
    HS.SchIterator_Destroy(It);
    If Old = Nil Then
    Begin
        HNote('FAILED: R20 not on the sheet');
        Exit;
    End;
    If Old.LibReference = 'MF52B 103F3435' Then
    Begin
        HNote('sheet already done');
        Exit;
    End;
    SchServer.ProcessControl.PreProcess(HS, '');
    HS.RemoveSchObject(Old);
    SchServer.RobotManager.SendMessage(HS.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, Old.I_ObjectAddress);
    O := SchServer.SchObjectFactory(eSchComponent, eCreate_Default);
    O.Location := Point(0, 0);
    O.CurrentPartID := 1;
    O.DisplayMode := 0;
    O.LibReference := 'MF52B 103F3435';
    O.ComponentDescription := HText;
    O.Designator.Text := 'R20';
    O.Comment.Text := 'NTC 10k';
    { pin 1 at the origin, same size as the symbol it replaces }
    Leg(O, '1', 20, 0);
    Leg(O, '2', 50, 1);
    Stroke(O, 20, 0, 23, 5);
    Stroke(O, 23, 5, 28, -5);
    Stroke(O, 28, -5, 33, 5);
    Stroke(O, 33, 5, 38, -5);
    Stroke(O, 38, -5, 43, 5);
    Stroke(O, 43, 5, 48, -5);
    Stroke(O, 48, -5, 50, 0);
    Stroke(O, 22, -9, 49, 9);
    Stroke(O, 15, -9, 22, -9);
    Detail(O, 'Manufacturer', 'Nanjing Shiheng');
    Detail(O, 'Manufacturer Part Number', 'MF52B 103F3435-100');
    Detail(O, 'LCSC Part Number', 'C394020');
    F := O.AddSchImplementation;
    F.ModelName := HName;
    F.ModelType := 'PCBLIB';
    F.AddDataFileLink(HName, '', 'PCBLib');
    F.IsCurrent := True;
    HS.RegisterSchObjectInContainer(O);
    SchServer.RobotManager.SendMessage(HS.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, O.I_ObjectAddress);
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_BeginModify, c_NoEventData);
    { the same ID, so the board still knows it as R20 }
    O.UniqueId := HId;
    O.RotateBy90(O.Location, eRotate90);
    O.RotateBy90(O.Location, eRotate90);
    O.MoveToXY(MilsToCoord(8900), MilsToCoord(4300));
    O.Designator.Autoposition := True;
    O.Comment.Autoposition := True;
    SchServer.RobotManager.SendMessage(O.I_ObjectAddress, c_BroadCast, SCHM_EndModify, c_NoEventData);
    SchServer.ProcessControl.PostProcess(HS, '');
    HS.GraphicallyInvalidate;
    D := Client.GetDocumentByPath(HBase + 'Power B3.SchDoc');
    If D <> Nil Then D.Modified := True;
    HNote('R20 redrawn on the sheet, ID ' + O.UniqueId);
End;

{ ---- board }

Function NetCalled(S : String) : IPCB_Net;
Var It : IPCB_BoardIterator; Q : IPCB_Net;
Begin
    Result := Nil;
    It := HB.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eNetObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    Q := It.FirstPCBObject;
    While Q <> Nil Do
    Begin
        If Q.Name = S Then Result := Q;
        Q := It.NextPCBObject;
    End;
    HB.BoardIterator_Destroy(It);
End;

Function PartCalled(S : String) : IPCB_Component;
Var It : IPCB_BoardIterator; Q : IPCB_Component;
Begin
    Result := Nil;
    It := HB.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eComponentObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    Q := It.FirstPCBObject;
    While Q <> Nil Do
    Begin
        If Q.Name.Text = S Then Result := Q;
        Q := It.NextPCBObject;
    End;
    HB.BoardIterator_Destroy(It);
End;

Procedure BackTrace(Q : IPCB_Net; X1, Y1, X2, Y2 : Double);
Var T : IPCB_Track;
Begin
    T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    T.Layer := eBottomLayer;
    T.X1 := HB.XOrigin + MMsToCoord(X1); T.Y1 := HB.YOrigin + MMsToCoord(Y1);
    T.X2 := HB.XOrigin + MMsToCoord(X2); T.Y2 := HB.YOrigin + MMsToCoord(Y2);
    T.Width := MMsToCoord(0.25);
    T.Net := Q;
    HB.AddPCBObject(T);
    PCBServer.SendMessageToRobots(HB.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, T.I_ObjectAddress);
End;

Procedure OneVia(Q : IPCB_Net; X, Y : Double);
Var A : IPCB_Via;
Begin
    A := PCBServer.PCBObjectFactory(eViaObject, eNoDimension, eCreate_Default);
    A.X := HB.XOrigin + MMsToCoord(X); A.Y := HB.YOrigin + MMsToCoord(Y);
    A.Size := MMsToCoord(0.5);
    A.HoleSize := MMsToCoord(0.3);
    A.LowLayer := eTopLayer;
    A.HighLayer := eBottomLayer;
    A.Net := Q;
    HB.AddPCBObject(A);
    PCBServer.SendMessageToRobots(HB.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, A.I_ObjectAddress);
End;

Procedure PadNets(C : IPCB_Component);
Var It : IPCB_GroupIterator; P : IPCB_Pad;
Begin
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePadObject));
    P := It.FirstPCBObject;
    While P <> Nil Do
    Begin
        If P.Net = Nil Then HNote('no net yet on pad ' + P.Name)
        Else HNote('pad ' + P.Name + ' ' + P.Net.Name + ' at ' + FloatToStr(CoordToMMs(P.X - HB.XOrigin)) + ', ' + FloatToStr(CoordToMMs(P.Y - HB.YOrigin)));
        P := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
End;

Function PadX(C : IPCB_Component; S : String) : TCoord;
Var It : IPCB_GroupIterator; P : IPCB_Pad;
Begin
    Result := 0;
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePadObject));
    P := It.FirstPCBObject;
    While P <> Nil Do
    Begin
        If P.Name = S Then Result := P.X;
        P := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
End;

Procedure PlaceHoles(C : IPCB_Component);
Begin
    If C.Layer = eBottomLayer Then
    Begin
        HNote('holes already placed');
        Exit;
    End;
    PCBServer.SendMessageToRobots(C.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
    C.Layer := eBottomLayer;
    C.Rotation := 0;
    { ground on the left, seen from the front }
    If PadX(C, '1') < PadX(C, '2') Then C.Rotation := 180;
    C.MoveToXY(HB.XOrigin + MMsToCoord(11), HB.YOrigin + MMsToCoord(3.15));
    C.NameOn := True;
    C.CommentOn := False;
    PCBServer.SendMessageToRobots(C.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
    { up the back to the end of the old trace }
    BackTrace(NetCalled('THERM'), 12.0, 3.15, 12.0, 11.75);
    BackTrace(NetCalled('THERM'), 12.0, 11.75, 11.4, 12.35);
    OneVia(NetCalled('THERM'), 11.4, 12.35);
    HNote('holes placed');
End;

{ X, Y: middle of the label }
Procedure PutLabel(S : String; X, Y : Double);
Var C : IPCB_Component; R : TCoordRect;
Begin
    C := PartCalled(S);
    PCBServer.SendMessageToRobots(C.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
    C.ChangeNameAutoposition(eAutoPos_Manual);
    PCBServer.SendMessageToRobots(C.Name.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
    C.Name.Size := MMsToCoord(0.7);
    C.Name.Width := MMsToCoord(0.15);
    C.Name.Rotation := 0;
    R := C.Name.BoundingRectangle;
    C.Name.MoveByXY(HB.XOrigin + MMsToCoord(X) - (R.Left + R.Right) Div 2, HB.YOrigin + MMsToCoord(Y) - (R.Bottom + R.Top) Div 2);
    PCBServer.SendMessageToRobots(C.Name.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
    PCBServer.SendMessageToRobots(C.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
End;

{ solder mask right over every via }
Procedure CoverVias;
Var It : IPCB_BoardIterator; Q, Old : IPCB_Rule; Done : Boolean;
Begin
    Done := False; Old := Nil;
    It := HB.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eRuleObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    Q := It.FirstPCBObject;
    While Q <> Nil Do
    Begin
        If Q.Name = 'CoverVias' Then Done := True;
        If Q.Name = 'SolderMaskExpansion' Then Old := Q;
        Q := It.NextPCBObject;
    End;
    HB.BoardIterator_Destroy(It);
    If Done Then
    Begin
        HNote('via rule already there');
        Exit;
    End;
    Q := PCBServer.PCBRuleFactory(eRule_SolderMaskExpansion);
    Q.Name := 'CoverVias';
    Q.Comment := 'Solder mask over every via';
    Q.Scope1Expression := 'IsVia';
    Q.Scope2Expression := 'All';
    { more than the via radius, so no opening is left }
    Q.Expansion := MMsToCoord(-0.5);
    HB.AddPCBObject(Q);
    If Old <> Nil Then Old.Scope1Expression := 'Not IsVia';
    HNote('via rule added');
End;

Procedure PourGround;
Var It : IPCB_BoardIterator; P : IPCB_Polygon; L : TInterfaceList; I : Integer;
Begin
    L := TInterfaceList.Create;
    It := HB.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePolyObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    P := It.FirstPCBObject;
    While P <> Nil Do
    Begin
        If P.Net <> Nil Then
            If P.Net.Name = 'GND' Then L.Add(P);
        P := It.NextPCBObject;
    End;
    HB.BoardIterator_Destroy(It);
    For I := 0 To L.Count - 1 Do
    Begin
        P := L.Items[I];
        P.SetState_CopperPourInvalid;
        P.Rebuild;
        P.CopperPourValidate;
    End;
    HNote('ground areas poured: ' + IntToStr(L.Count));
End;

Procedure CountThings;
Var It : IPCB_BoardIterator; O : IPCB_Primitive; T, A : Integer;
Begin
    T := 0; A := 0;
    It := HB.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject));
    It.AddFilter_LayerSet(MkSet(eTopLayer, eBottomLayer, eMultiLayer));
    It.AddFilter_Method(eProcessAll);
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        If (Not O.InComponent) And (Not O.InPolygon) Then
        Begin
            If O.ObjectId = eViaObject Then A := A + 1 Else T := T + 1;
        End;
        O := It.NextPCBObject;
    End;
    HB.BoardIterator_Destroy(It);
    HNote('traces ' + IntToStr(T) + ', vias ' + IntToStr(A));
End;

Procedure AddThermistorHoles;
Var D : IServerDocument; C : IPCB_Component;
Begin
    HL := TStringList.Create;
    Client.ShowDocument(Client.OpenDocument('PCB', HBase + 'John.PcbDoc'));
    HB := PCBServer.GetPCBBoardByPath(HBase + 'John.PcbDoc');
    If HB = Nil Then
    Begin
        HNote('FAILED: board not open');
        Exit;
    End;
    CountThings;
    MakeLibrary;
    SwapOnSheet;
    Client.ShowDocument(Client.OpenDocument('PCB', HBase + 'John.PcbDoc'));
    C := PartCalled('R20');
    PCBServer.PreProcess;
    CoverVias;
    If C <> Nil Then
    Begin
        If C.Pattern <> HName Then
        Begin
            HB.RemovePCBObject(C);
            C := Nil;
        End
        Else PlaceHoles(C);
    End;
    PCBServer.PostProcess;
    If C = Nil Then
    Begin
        HB.ViewManager_FullUpdate;
        HNote('old R20 off the board. Now use Design, Import Changes, then run this again');
        Exit;
    End;
    PCBServer.PreProcess;
    PutLabel('R20', 11, 4.75);
    PCBServer.PostProcess;
    PCBServer.PreProcess;
    PourGround;
    PCBServer.PostProcess;
    PadNets(PartCalled('R20'));
    HB.ViewManager_FullUpdate;
    CountThings;
    D := Client.GetDocumentByPath(HBase + 'John.PcbDoc');
    If D <> Nil Then D.Modified := True;
    HNote('all done');
End;
