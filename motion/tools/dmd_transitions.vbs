' One cached FlexDMD actor at a time. Alpha, trajectories and trails are all
' baked. The timer visits the marks, never the pixels or individual lamps.
Dim fxCache,fxStage,fxActor,fxPlaying,fxDue,fxUntil,fxOwner,fxTurn
Dim fxCue,fxPulse,fxMarks,fxIndex,fxTail,fxIncoming,fxCut,fxDestination

Sub WarmTransitions()
    Dim fxName,paths(11),i,actor
    FxReset
    Set fxCache=NewMap()
    fxStage=hpGeneration
    On Error Resume Next
    For Each fxName In FxNames()
        For i=0 To 11
            paths(i)="hp-display/scenes/FX" & fxName & Right("0" & i,2) & ".png"
        Next
        Err.Clear
        Set actor=hpDisplay.NewVideo("FilmMagic",Join(paths,"|"))
        actor.SetBounds 0,0,256,70
        actor.Loop=False
        actor.Seek 0
        If Err.Number=0 Then
            fxCache.Add fxName,actor
        Else
            RuleLog "transition","unavailable " & fxName
        End If
        Set actor=Nothing
    Next
    Err.Clear
    On Error GoTo 0
End Sub

Sub FxDetach()
    If Not fxPlaying Then Exit Sub
    fxPlaying=False: fxUntil=0
    On Error Resume Next
    If hpDisplayReady And fxStage=hpGeneration Then
        Err.Clear
        hpDisplay.LockRenderThread
        If Err.Number=0 Then
            If hpDisplay.Stage.HasChild("FilmMagic") Then hpDisplay.Stage.RemoveActor fxActor
            If Err.Number<>0 Then RuleLog "transition","remove error " & Err.Description
            hpDisplay.UnlockRenderThread
        End If
    End If
    Set fxActor=Nothing
    Err.Clear
    On Error GoTo 0
End Sub

Sub FxReset()
    FxDetach
    fxDue=0: fxTail=0: fxOwner="": fxCue="": fxIncoming="": fxDestination=""
End Sub

Sub FxShow(ByVal name,ByVal atMs)
    Dim problem
    If GameTime-atMs>=DmdBeatMs Or Not fxCache.Exists(name) Then Exit Sub
    FxDetach
    On Error Resume Next
    Err.Clear
    Set fxActor=fxCache(name)
    hpDisplay.LockRenderThread
    If Err.Number=0 Then
        fxActor.Seek (GameTime-atMs)/1000
        If Err.Number=0 Then hpDisplay.Stage.AddActor fxActor
        If Err.Number=0 Then
            fxPlaying=True: fxUntil=atMs+DmdBeatMs
        Else
            problem=Err.Description
        End If
        hpDisplay.UnlockRenderThread
    Else
        problem=Err.Description
    End If
    Err.Clear
    On Error GoTo 0
    If problem<>"" Then RuleLog "transition","attach error " & problem
    If rulesLogPath<>"" And fxPlaying Then RuleLog "transition",fxOwner & " " & name & " late=" & (GameTime-atMs)
End Sub

Function FxEligible(ByVal id)
    FxEligible=False
    Select Case id
        Case "","BallSaved","ShootAgain","ExtraBall","Hurry","TimeAdded","HonourWin": Exit Function
        Case "PitchCatch","PitchCupReady","PitchExit","PitchJackpot","PitchCupLit","BombClear","BombPotion"
            FxEligible=True
        Case Else
            FxEligible=(Left(id,7)<>"Lesson:" And Not DmdInstantCard(id))
    End Select
End Function

Sub FxPlan(ByVal pulse,ByVal cue,ByVal marks)
    fxPulse=pulse: fxCue=cue: fxMarks=marks: fxIndex=0
End Sub

Sub FxOpen(ByVal id)
    Dim incoming
    If fxCut=GameTime And (fxDestination="" Or fxDestination=id) Then incoming=fxIncoming
    FxReset
    If Not hpDisplayReady Or fxStage<>hpGeneration Or Not IsObject(fxCache) Then Exit Sub
    If Not FxEligible(id) Or visualScene<>id Or dmdSceneUntil-GameTime<DmdBeatMs Then Exit Sub
    fxOwner=id: fxTurn=skillTurn: fxTail=dmdSceneUntil-DmdBeatMs
    If Left(id,5)="Mode_" Then FxMode id
    If incoming<>"" Then
        FxShow incoming & "In",GameTime
    ElseIf id="BombPotion" Or id="BombClear" Then
        FxShow "BrewIn",GameTime
    End If
    fxDue=GameTime
    FxAdvance
End Sub

Sub FxFinish()
    Dim incoming,target
    If fxOwner<>"" And fxOwner=visualScene And fxPlaying And skillTurn=fxTurn Then
        incoming=fxIncoming: target=fxDestination
    End If
    FxReset
    fxIncoming=incoming: fxDestination=target: fxCut=GameTime
End Sub

Sub FxBridge()
    Dim i,q,style
    If AwardOwnsFilm() Then
        If Not DmdRequestCurrent(awNext) Then Exit Sub
        fxDestination=awNext(0)
        Select Case fxOwner
            Case "PitchCatch": style="Catch"
            Case "PitchCupReady": style="Cup"
            Case "Jackpot","SuperJackpot","PitchJackpot","PitchCupLit","PitchExit": style="Prize"
            Case Else: style="Gold"
        End Select
    ElseIf IsArray(dmdSceneQueue) Then
        For i=0 To UBound(dmdSceneQueue)
            q=dmdSceneQueue(i)
            If FxEligible(q(0)) Then
                If DmdRequestCurrent(q) Then style="Gold": Exit For
            End If
        Next
    End If
    If style="" Then Exit Sub
    FxShow style & "Out",fxTail
    If fxPlaying Then fxIncoming=style
End Sub

Sub FxAdvance()
    Dim epoch,stamp
    If fxDue=0 And fxOwner="" Then Exit Sub
    If Not hpDisplayReady Or fxStage<>hpGeneration Or fxOwner<>visualScene Or skillTurn<>fxTurn Then FxReset: Exit Sub
    If Not FilmOnGlass() Or Not FilmAdmitted(fxOwner) Or hxPanel<>"" Then FxReset: Exit Sub
    If fxPlaying And GameTime>=fxUntil Then FxDetach
    If fxCue<>"" Then
        epoch=CinemaFilmEpoch(fxCue,modeEpoch)
        Do While fxIndex<=UBound(fxMarks)
            stamp=epoch+fxMarks(fxIndex)
            If stamp>GameTime Then Exit Do
            ' An incoming bridge owns the first beat. Never replay a missed crest.
            If stamp>=dmdSceneStart And stamp<fxTail And Not fxPlaying Then FxShow fxPulse,stamp
            fxIndex=fxIndex+1
        Loop
        If fxIndex>UBound(fxMarks) Then fxCue=""
    End If
    If fxTail>0 And GameTime>=fxTail Then
        FxBridge
        fxTail=0
    End If
    fxDue=fxTail
    If fxCue<>"" Then fxDue=MinValue(fxDue,stamp)
    If fxPlaying Then
        If fxDue=0 Or fxUntil<fxDue Then fxDue=fxUntil
    End If
End Sub
