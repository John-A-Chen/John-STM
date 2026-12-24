{ Desk Cube board 3: gives the two inner planes their nets. }
Const
    PlaneBase = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Procedure SetPlanes;
Var B : IPCB_Board; T : TStringList;
Begin
    T := TStringList.Create;
    B := PCBServer.GetPCBBoardByPath(PlaneBase + 'Desk Cube Board 3 Square.PcbDoc');
    If B = Nil Then
    Begin
        T.Add('FAILED: board not open');
        T.SaveToFile(PlaneBase + 'scripts\SetPlanes.log');
        Exit;
    End;
    PCBServer.PreProcess;
    B.InternalPlaneNetName[eInternalPlane1] := 'GND';
    B.InternalPlaneNetName[eInternalPlane2] := '+3V3';
    PCBServer.PostProcess;
    B.ViewManager_FullUpdate;
    T.Add('plane 1 ' + B.InternalPlaneNetName[eInternalPlane1]);
    T.Add('plane 2 ' + B.InternalPlaneNetName[eInternalPlane2]);
    T.SaveToFile(PlaneBase + 'scripts\SetPlanes.log');
End;
