{ Desk Cube board 3 review: takes out seven spare test pads and gives the
  other seven the small DMMS test pad. Runs once. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';
    Spare = ',TP1,TP2,TP3,TP4,TP6,TP8,TP9,';

Var
    Sheet : ISch_Document;
    LogLines : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\ReviewTestPads.log');
End;

Function OpenSheet(FileName : String) : Boolean;
Begin
    Client.ShowDocument(Client.OpenDocument('SCH', Base + FileName));
    Sheet := SchServer.GetSchDocumentByPath(Base + FileName);
    Result := Sheet <> Nil;
    If Not Result Then Note('FAILED to open ' + FileName);
End;

Procedure SmallPad(C : ISch_Component);
Var It : ISch_Iterator; M : ISch_Implementation;
Begin
    It := C.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eImplementation));
    M := It.FirstSchObject;
    While M <> Nil Do
    Begin
        If M.ModelType = 'PCBLIB' Then
        Begin
            M.ModelName := 'Test Point';
            M.ClearAllDatafileLinks;
            M.AddDataFileLink('Test Point', '', 'PCBLib');
            Note(C.Designator.Text + ' now uses Test Point');
        End;
        M := It.NextSchObject;
    End;
    C.SchIterator_Destroy(It);
    { bare copper, nothing to buy }
    C.ComponentKind := eComponentKind_Standard_NoBOM;
End;

Procedure FixSheet(FileName : String);
Var
    It : ISch_Iterator; O : ISch_GraphicalObject; L, Gone, Keep : TInterfaceList;
    I, X, Y : Integer; D : IServerDocument; Cols : String;
Begin
    If Not OpenSheet(FileName) Then Exit;
    Gone := TInterfaceList.Create;
    Keep := TInterfaceList.Create;
    Cols := ',';
    It := Sheet.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        If Copy(O.Designator.Text, 1, 2) = 'TP' Then
        Begin
            If Pos(',' + O.Designator.Text + ',', Spare) > 0 Then
            Begin
                Gone.Add(O);
                Cols := Cols + IntToStr(CoordToMils(O.Location.X)) + ',';
            End
            Else Keep.Add(O);
        End;
        O := It.NextSchObject;
    End;
    Sheet.SchIterator_Destroy(It);
    SchServer.ProcessControl.PreProcess(Sheet, '');
    { each spare pad has one stub and one net name straight below it }
    If Gone.Count > 0 Then
    Begin
        It := Sheet.SchIterator_Create;
        It.AddFilter_ObjectSet(MkSet(eWire, eNetLabel, ePowerObject));
        O := It.FirstSchObject;
        While O <> Nil Do
        Begin
            X := CoordToMils(O.Location.X); Y := CoordToMils(O.Location.Y);
            If O.ObjectId = eWire Then
            Begin
                X := CoordToMils(O.Vertex[1].X); Y := CoordToMils(O.Vertex[1].Y);
            End;
            If (Y > 1500) And (Y < 2000) And (Pos(',' + IntToStr(X) + ',', Cols) > 0) Then Gone.Add(O);
            O := It.NextSchObject;
        End;
        Sheet.SchIterator_Destroy(It);
    End;
    For I := 0 To Gone.Count - 1 Do
    Begin
        Sheet.RemoveSchObject(Gone.Items[I]);
        SchServer.RobotManager.SendMessage(Sheet.I_ObjectAddress, c_BroadCast,
            SCHM_PrimitiveRegistration, Gone.Items[I].I_ObjectAddress);
    End;
    For I := 0 To Keep.Count - 1 Do SmallPad(Keep.Items[I]);
    SchServer.ProcessControl.PostProcess(Sheet, '');
    Sheet.GraphicallyInvalidate;
    D := Client.GetDocumentByPath(Base + FileName);
    If D <> Nil Then D.Modified := True;
    Note(FileName + ': objects removed ' + IntToStr(Gone.Count) + ', pads kept ' + IntToStr(Keep.Count));
End;

Procedure ReviewTestPads;
Var W : IWorkspace; P : IProject;
Begin
    LogLines := TStringList.Create;
    W := GetWorkspace;
    P := W.DM_GetProjectFromPath(Base + 'Desk Cube Board 3.PrjPcb');
    If P = Nil Then
    Begin
        Note('FAILED: board project is not open');
        Exit;
    End;
    P.DM_AddSourceDocument(Base + 'libraries\Test Point.PcbLib');
    Note('library added to the project');
    FixSheet('Power B3.SchDoc');
    FixSheet('MCU U575.SchDoc');
    Note('all done');
End;
