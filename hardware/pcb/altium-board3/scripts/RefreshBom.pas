{ Desk Cube board 3: opens the ActiveBOM so Altium looks up stock and prices, then saves it. Run OpenBom, wait, then SaveBom. }
Const
    BBase = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Procedure Note(S : String);
Var L : TStringList;
Begin
    L := TStringList.Create;
    L.Add(S);
    L.SaveToFile(BBase + 'scripts\RefreshBom.log');
End;

Procedure OpenBom;
Var D : IServerDocument; W : IWorkspace; P : IProject; I : Integer; Had : Boolean;
Begin
    W := GetWorkspace;
    P := W.DM_GetProjectFromPath(BBase + 'Desk Cube Board 3.PrjPcb');
    If P = Nil Then P := W.DM_FocusedProject;
    Had := False;
    For I := 0 To P.DM_LogicalDocumentCount - 1 Do
        If P.DM_LogicalDocuments(I).DM_FileName = 'Desk Cube Board 3.BomDoc' Then Had := True;
    If Not Had Then P.DM_AddSourceDocument(BBase + 'Desk Cube Board 3.BomDoc');
    P.DM_Compile;
    D := Client.OpenDocument('BOMDOC', BBase + 'Desk Cube Board 3.BomDoc');
    If D = Nil Then Begin Note('no document'); Exit; End;
    Client.ShowDocument(D);
    Note('open ' + P.DM_ProjectFileName);
End;

Procedure SaveBom;
Var D : IServerDocument;
Begin
    D := Client.GetDocumentByPath(BBase + 'Desk Cube Board 3.BomDoc');
    If D = Nil Then Begin Note('not open'); Exit; End;
    D.Modified := True;
    D.DoFileSave('');
    Note('saved');
End;
