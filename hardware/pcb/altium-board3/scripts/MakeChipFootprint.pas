{ puts KiCad's published 40-pin 5 x 5 mm QFN land pattern (0.4 mm pitch,
  3.5 mm centre pad) into an Altium library, for the AXP2101 }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    Lib : IPCB_Library;
    Comp : IPCB_LibComponent;

Procedure Pad(Name : String; X, Y, W, H : Double);
Var P : IPCB_Pad;
Begin
    P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
    P.Mode := ePadMode_Simple;
    P.HoleSize := 0;
    P.Layer := eTopLayer;
    P.X := MMsToCoord(X);
    P.Y := MMsToCoord(Y);
    P.TopXSize := MMsToCoord(W);
    P.TopYSize := MMsToCoord(H);
    P.TopShape := eRectangular;
    P.Name := Name;
    Comp.AddPCBObject(P);
End;

Procedure Edge(X1, Y1, X2, Y2 : Double; Lay : TLayer; Wide : Double);
Var T : IPCB_Track;
Begin
    T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    T.Layer := Lay;
    T.X1 := MMsToCoord(X1); T.Y1 := MMsToCoord(Y1);
    T.X2 := MMsToCoord(X2); T.Y2 := MMsToCoord(Y2);
    T.Width := MMsToCoord(Wide);
    Comp.AddPCBObject(T);
End;

Procedure MakeChipFootprint;
Var D : IServerDocument; S : TStringList; Dot : IPCB_Arc; W : IWorkspace; Prj : IProject;
Begin
    S := TStringList.Create;
    D := Client.OpenNewDocument('PCBLIB', 'AXP2101.PcbLib', 'AXP2101.PcbLib', False);
    Client.ShowDocument(D);
    Lib := PCBServer.GetCurrentPCBLibrary;
    If Lib = Nil Then
    Begin
        S.Add('FAILED: no library');
        S.SaveToFile(Base + 'scripts\MakeChipFootprint.log');
        Exit;
    End;
    Comp := PCBServer.CreatePCBLibComp;
    Comp.Name := 'AXP2101 QFN-40';
    Comp.Description := 'QFN-40, 5 x 5 mm, 0.4 mm pitch, 3.5 mm centre pad (KiCad VQFN-40-1EP_5x5mm_P0.4mm_EP3.5x3.5mm)';
    Lib.RegisterComponent(Comp);
    PCBServer.PreProcess;
    Pad('1', -2.450, 1.800, 0.850, 0.200);
    Pad('2', -2.450, 1.400, 0.850, 0.200);
    Pad('3', -2.450, 1.000, 0.850, 0.200);
    Pad('4', -2.450, 0.600, 0.850, 0.200);
    Pad('5', -2.450, 0.200, 0.850, 0.200);
    Pad('6', -2.450, -0.200, 0.850, 0.200);
    Pad('7', -2.450, -0.600, 0.850, 0.200);
    Pad('8', -2.450, -1.000, 0.850, 0.200);
    Pad('9', -2.450, -1.400, 0.850, 0.200);
    Pad('10', -2.450, -1.800, 0.850, 0.200);
    Pad('11', -1.800, -2.450, 0.200, 0.850);
    Pad('12', -1.400, -2.450, 0.200, 0.850);
    Pad('13', -1.000, -2.450, 0.200, 0.850);
    Pad('14', -0.600, -2.450, 0.200, 0.850);
    Pad('15', -0.200, -2.450, 0.200, 0.850);
    Pad('16', 0.200, -2.450, 0.200, 0.850);
    Pad('17', 0.600, -2.450, 0.200, 0.850);
    Pad('18', 1.000, -2.450, 0.200, 0.850);
    Pad('19', 1.400, -2.450, 0.200, 0.850);
    Pad('20', 1.800, -2.450, 0.200, 0.850);
    Pad('21', 2.450, -1.800, 0.850, 0.200);
    Pad('22', 2.450, -1.400, 0.850, 0.200);
    Pad('23', 2.450, -1.000, 0.850, 0.200);
    Pad('24', 2.450, -0.600, 0.850, 0.200);
    Pad('25', 2.450, -0.200, 0.850, 0.200);
    Pad('26', 2.450, 0.200, 0.850, 0.200);
    Pad('27', 2.450, 0.600, 0.850, 0.200);
    Pad('28', 2.450, 1.000, 0.850, 0.200);
    Pad('29', 2.450, 1.400, 0.850, 0.200);
    Pad('30', 2.450, 1.800, 0.850, 0.200);
    Pad('31', 1.800, 2.450, 0.200, 0.850);
    Pad('32', 1.400, 2.450, 0.200, 0.850);
    Pad('33', 1.000, 2.450, 0.200, 0.850);
    Pad('34', 0.600, 2.450, 0.200, 0.850);
    Pad('35', 0.200, 2.450, 0.200, 0.850);
    Pad('36', -0.200, 2.450, 0.200, 0.850);
    Pad('37', -0.600, 2.450, 0.200, 0.850);
    Pad('38', -1.000, 2.450, 0.200, 0.850);
    Pad('39', -1.400, 2.450, 0.200, 0.850);
    Pad('40', -1.800, 2.450, 0.200, 0.850);
    Pad('41', 0.000, -0.000, 3.500, 3.500);
    Edge(-2.61, -2.61, -2.15, -2.61, eTopOverlay, 0.12);
    Edge(-2.61, -2.61, -2.61, -2.15, eTopOverlay, 0.12);
    Edge(2.61, -2.61, 2.15, -2.61, eTopOverlay, 0.12);
    Edge(2.61, -2.61, 2.61, -2.15, eTopOverlay, 0.12);
    Edge(2.61, 2.61, 2.15, 2.61, eTopOverlay, 0.12);
    Edge(2.61, 2.61, 2.61, 2.15, eTopOverlay, 0.12);
    Edge(-2.61, 2.61, -2.15, 2.61, eTopOverlay, 0.12);
    Edge(-2.95, -2.95, 2.95, -2.95, eMechanical15, 0.05);
    Edge(2.95, -2.95, 2.95, 2.95, eMechanical15, 0.05);
    Edge(2.95, 2.95, -2.95, 2.95, eMechanical15, 0.05);
    Edge(-2.95, 2.95, -2.95, -2.95, eMechanical15, 0.05);
    { pin 1 dot }
    Dot := PCBServer.PCBObjectFactory(eArcObject, eNoDimension, eCreate_Default);
    Dot.Layer := eTopOverlay;
    Dot.XCenter := MMsToCoord(-2.65); Dot.YCenter := MMsToCoord(2.3);
    Dot.Radius := MMsToCoord(0.1); Dot.LineWidth := MMsToCoord(0.2);
    Dot.StartAngle := 0; Dot.EndAngle := 360;
    Comp.AddPCBObject(Dot);
    PCBServer.PostProcess;
    Lib.CurrentComponent := Comp;
    Lib.Board.ViewManager_FullUpdate;
    D.SetFileName(Base + 'libraries\AXP2101.PcbLib');
    D.Modified := True;
    D.DoFileSave('PCBLIB');
    S.Add('footprint made');
    W := GetWorkspace;
    Prj := W.DM_GetProjectFromPath(Base + 'Desk Cube Board 3.PrjPcb');
    If Prj = Nil Then S.Add('FAILED: board project is not open')
    Else
    Begin
        Prj.DM_AddSourceDocument(Base + 'libraries\AXP2101.PcbLib');
        Prj.DM_AddSourceDocument(Base + 'libraries\Test Point.PcbLib');
        S.Add('libraries added to the project');
    End;
    S.SaveToFile(Base + 'scripts\MakeChipFootprint.log');
End;
