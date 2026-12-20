' A switch owns one small batch, including early exits from the rules.
' No dictionary, render calls or per-frame scans on a switch with no awards.
Dim awDepth,awCount,awCards(15),awBall,awEvent,awNext,awOwner,awStart
Dim awCupCount,awCupTotal,awActive,awLine,awKind,awUntil,awTurn,awGeneration
Dim awPlate,awLabel,awFace,awLayer,awPending,awReview,awVoiceUntil,awWin
Dim awFilm,awPanel,awSavedY,awCheckAt,awPosted,awRipple,awSubject

' Prime only the films used by overlapping awards. FlexDMD caches each GIF on
' NewVideo. No warm-up actor joins the stage or owns a game timer.
' Set to False for on-demand loading on memory-constrained cabinets.
Const PreloadAwardFilms=True
Dim awFontReady,awPrimed
Sub WarmAwardScenes()
    Dim name,tmp,d,clips,starts,hold,tail,flavor
    If Not PreloadAwardFilms Or Not hpDisplayReady Or Not awFontReady Then Exit Sub
    If awPrimed=hpGeneration Then Exit Sub
    awPrimed=hpGeneration
    WarmTransitions
    On Error Resume Next
    flavor=dmdPlannedFlavor
    For Each name In Array("Snitch","Hall","Travel","Crest","Wand","Potion","Bolt","Book","Knight")
        Set tmp=hpDisplay.NewVideo("Prime","hp-display/scenes/Award" & name & ".gif")
        Set tmp=Nothing
    Next
    For Each name In Array("PitchMatch","PitchCatch","PitchCupReady","PitchCupLit","PitchJackpot", _
        "PitchLoop1","PitchLoop2","PitchLoop3","PitchLoop4","PitchLoop5","PitchExit","HorcruxDiadem", _
        "LessonComplete","TermComplete","HonourExam","BombClear","BombPotion", _
        "Mode_Hallows","Mode_Trio","Mode_Battle","Mode_WorldCup","Jackpot","SuperJackpot")
        d=DmdSceneData(name)
        tail=DmdPlan(d(4),d(5),d(3),clips,starts)
        hold=0
        If UBound(clips)>=0 Then hold=MaxValue(0,tail+CalloutTailMs-d(1))
        Set tmp=hpDisplay.NewVideo("Prime","hp-display/scenes/" & name & "-h" & hold & ".gif")
        Set tmp=Nothing
    Next
    dmdPlannedFlavor=flavor
    Err.Clear
    On Error GoTo 0
End Sub

Sub AwardBegin(ByVal ballId)
    If awDepth=0 Then
        awCount=0: awBall=ballId: awEvent=awEvent+1: awSubject="": awRipple=False
    End If
    awDepth=awDepth+1
End Sub

Sub AwardTrace(ByVal decision)
    If rulesLogPath<>"" Then RuleLog "choreo","event=" & awEvent & " ball=" & awBall & " " & decision
End Sub

Sub PlayDmdScene(ByVal id,ByVal priority,ByVal texts)
    If awDepth>0 And awCount<=UBound(awCards) Then
        awCards(awCount)=Array(id,priority,texts)
        awCount=awCount+1
        Exit Sub
    End If
    If awDepth>0 Then AwardTrace "overflow " & id
    PublishScene id,priority,texts
End Sub

Function AwardRank(ByVal id,ByVal priority)
    Select Case id
        Case "HonourWin","BallSaved","ShootAgain","ExtraBall": AwardRank=120
        Case "PitchCatch","PitchCupReady": AwardRank=110
        Case "SuperJackpot","PitchExit": AwardRank=105
        Case "Jackpot","PitchJackpot","PitchCupLit": AwardRank=100
        Case "LessonComplete","TermComplete","HonourExam","HonourPassed","HonourAllYears": AwardRank=95
        Case "BombClear": AwardRank=85
        Case Else
            If Left(id,7)="Lesson:" Then
                AwardRank=1
            ElseIf Left(id,5)="Mode_" Then
                AwardRank=90
            ElseIf Left(id,9)="PitchLoop" Or Left(id,8)="NoteTrio" Then
                AwardRank=92
            ElseIf DmdInstantCard(id) Then
                AwardRank=10+priority
                If Left(id,4)="Bomb" Then AwardRank=50
                If Left(id,8)="NoteStop" Then AwardRank=45
            Else
                AwardRank=70+priority
            End If
    End Select
End Function

Function AwardLesson(ByVal id)
    Select Case id
        Case "LessonComplete","TermComplete","HonourExam","HonourPassed","HonourAllYears": AwardLesson=True
        Case Else: AwardLesson=False
    End Select
End Function

Sub AwardLessonLights()
    ' Keep the physical switch response immediate. A paired lesson gets its
    ' own gold ripple after the catch wash, instead of fighting it.
    If awDepth>0 Then
        awRipple=True: awSubject=LessonNames(CurrentLesson())
    Else
        StartLessonRipple: GIEvent "LessonComplete"
    End If
End Sub

Sub AwardEnd()
    If awDepth=0 Then Exit Sub
    awDepth=awDepth-1
    If awDepth>0 Then Exit Sub
    If awCount>0 Then AwardResolve
    If awRipple Then
        awRipple=False
        StartLessonRipple: GIEvent "LessonComplete"
    End If
End Sub

Sub AwardResolve()
    Dim i,k,n,best,rank,main,q,follow,mainId,hasTravel,hasCatch,hasBomb,roleName,hasUpgrade
    n=awCount
    awCount=0
    If n=1 Then
        q=awCards(0): awCards(0)=Empty
        PublishScene q(0),q(1),q(2)
        Exit Sub
    End If
    rank=-1: follow=-1
    For i=0 To n-1
        q=awCards(i): k=AwardRank(q(0),q(1))
        If k>=rank Then rank=k: best=i
        If AwardLesson(q(0)) Then follow=i
        If Left(q(0),8)="NoteStop" Then hasTravel=True
        If Left(q(0),4)="Bomb" Then hasBomb=True
        If q(0)="SuperJackpot" Then hasUpgrade=True
        Select Case q(0)
            Case "PitchCatch","PitchCupReady": hasCatch=True
            Case "PitchElite": roleName="S-CLASS"
            Case "PitchChaser","PitchKeeper","PitchSeeker": roleName=UCase(Mid(q(0),6))
        End Select
    Next
    main=awCards(best): mainId=main(0)
    PublishScene mainId,main(1),main(2)
    If awPosted And hasBomb And AwardLesson(mainId) And fxOwner=mainId Then
        FxShow "BrewIn",GameTime: fxDue=fxUntil
    End If
    If awPosted And hasCatch And (mainId="PitchCatch" Or mainId="PitchCupReady") Then
        If mainId="PitchCupReady" Then
            If roleName<>"" Then roleName="  *  " & roleName
            AwardCaption "SNITCH CAUGHT" & roleName,"Snitch",4
        ElseIf roleName<>"" Then
            AwardCaption "PROMOTED  *  " & roleName,"Snitch",4
        End If
    End If
    ' Capture the actual award, including the time bonus, before the next lesson changes it.
    If follow>=0 And follow<>best And rank>=100 And rank<120 Then
        If awPosted And Not IsArray(awNext) Then
            q=awCards(follow)
            awNext=Array(q(0),q(1),q(2),GameTime,skillTurn,awEvent,awBall,hpGeneration,awSubject)
            If q(0)="LessonComplete" Then awRipple=False
            awOwner=mainId: awStart=dmdSceneStart
            AwardTrace "pair " & mainId & " then " & q(0)
            awCards(follow)=Empty
        End If
    End If
    For i=0 To n-1
        If i<>best And IsArray(awCards(i)) Then
            q=awCards(i)
            If hasUpgrade And q(0)="Jackpot" Then
                AwardTrace "upgraded jackpot"
            ElseIf Not DmdInstantCard(q(0)) Then
                PublishScene q(0),q(1),q(2)
            ElseIf hasCatch And (q(0)="PitchElite" Or q(0)="PitchChaser" Or q(0)="PitchSeeker" Or q(0)="PitchKeeper") Then
                AwardTrace "merged " & q(0) & " into " & mainId
            ElseIf hasBomb And Left(q(0),8)="NoteBrew" Then
                AwardTrace "merged " & q(0) & " into " & mainId
                AwardCaption "POTION COMPLETE","Potion",3
            ElseIf hasTravel And q(0)="NoteExtraLit" Then
                AwardTrace "merged extra ball into travel"
            Else
                AwardCompact q(0),q(2)
            End If
        End If
        awCards(i)=Empty
    Next
End Sub

Sub AwardCompact(ByVal id,ByVal texts)
    Dim label,amount,kind,beats
    kind="Crest": beats=3
    If IsArray(texts) Then amount=texts(1)
    Select Case id
        Case "PitchJackpot"
            label="JACKPOT x" & awCupCount & "   " & FormatNumber(awCupTotal,0): kind="Snitch"
        Case "PitchCupLit": label="SUPER LIT  *  UPPER LOOP": kind="Snitch"
        Case "PitchExit": label="SUPER CASHOUT  " & amount: kind="Snitch"
        Case "PitchCatch","PitchCupReady"
            label="SNITCH  " & amount
            If id="PitchCupReady" Then label=label & "  CUP READY"
            kind="Snitch": beats=4
            AwardCatchVoice
        Case "PitchGoal": label="GOAL   +10 POINTS": kind="Snitch"
        Case "PitchMatch": label="SNITCH  *  " & amount: kind="Snitch"
        Case "PitchBonus": label="QUIDDITCH  " & amount: kind="Snitch"
        Case "PitchBuild": label="SUPER VALUE  " & amount: kind="Snitch"
        Case "PitchDouble": label="DOUBLED JACKPOTS": kind="Snitch"
        Case "PitchTryouts": label="QUIDDITCH TRYOUTS": kind="Snitch"
        Case "PitchTime": label="MATCH OVER": kind="Snitch"
        Case "NoteExtraLit": label="EXTRA BALL LIT"
        Case "NoteTravel": label="TRAVEL LIT  *  SHOOT SCOOP": kind="Travel"
        Case "NoteBrew": label="POTION READY": kind="Potion"
        Case "BombClear": label="BOMB  " & amount: kind="Potion": beats=4
        Case "NoteShield","NoteMaxima": label="PROTEGO  " & amount
        Case "NoteFrenzy": label="FRENZY  " & amount
        Case "NoteTripleLit": label="TRIPLE LIT"
        Case "NoteFawkes": label="FAWKES SAVE"
        Case Else
            If Left(id,9)="PitchLoop" Then
                label="LOOP x" & Mid(id,10) & "   " & amount: kind="Snitch": beats=2
            ElseIf Left(id,8)="NoteStop" Then
                label=TravelName(CInt(Mid(id,9))) & "  *  " & amount: kind="Travel": beats=4
                If id="NoteStop2" Then label="BROOMSTICK  *  EXTRA BALL LIT"
                If InStr(1,amount,"Geminio",1)>0 Then label=TravelName(CInt(Mid(id,9))) & "  *  GEMINIO x" & gemValue
            ElseIf Left(id,8)="NoteTrio" Then
                label=Mid(id,9) & "  " & amount: kind="Wand"
            ElseIf Left(id,8)="NoteLock" Or Left(id,10)="NoteRelock" Then
                label="BALL " & Right(id,1) & " LOCKED": kind="Wand"
            ElseIf Left(id,4)="Bomb" Then
                label=amount: kind="Potion"
            ElseIf Left(id,8)="NoteBrew" Then
                label="BREW  " & amount: kind="Potion"
            ElseIf Left(id,5)="Pitch" Then
                label="QUIDDITCH  *  " & Mid(id,6): kind="Snitch"
            Else
                label=Trim(Mid(id,5) & "  " & amount)
            End If
    End Select
    Select Case id
        Case "NoteHarry","NoteTrioHarry": kind="Bolt"
        Case "NoteHermione","NoteTrioHermione": kind="Book"
        Case "NoteRon","NoteTrioRon": kind="Knight"
    End Select
    AwardTrace "compact " & id
    AwardCaption label,kind,beats
End Sub

' Voice handoff has a hard deadline. A late Catch must never speak over the next film.
Sub AwardCatchVoice()
    awVoiceUntil=GameTime+250: awWin=skillTurn
    AwardTryVoice
End Sub
Sub AwardTryVoice()
    If GameTime>=awVoiceUntil Or ended Or skillTurn<>awWin Then
        awVoiceUntil=0
    ElseIf Not CalloutBusy(6) Then
        awVoiceUntil=0
        GameCallout "Catch",6
    End If
End Sub

Function AwardOwnsFilm()
    AwardOwnsFilm=False
    If IsArray(awNext) Then AwardOwnsFilm=(awOwner=dmdSceneId And awStart=dmdSceneStart)
End Function

Sub AwardFollow()
    Dim q
    q=awNext: awNext=Empty
    If q(4)<>skillTurn Or ended Or q(7)<>hpGeneration Then Exit Sub
    If Not DmdRequestCurrent(q) Then
        AwardTrace "expired follow " & q(0)
        Exit Sub
    End If
    If Not DmdCanStart(q(0),q(1)) Then
        DmdQueueScene q(0),q(1),q(2)
        Exit Sub
    End If
    If rulesLogPath<>"" Then RuleLog "choreo","event=" & q(5) & " ball=" & q(6) & " follow " & q(0)
    DmdStartScene q(0),q(1),q(2)
    If q(0)="LessonComplete" Then
        If LessonLightsAllowed() Then
            StartLessonRipple: GIEvent "LessonComplete"
        End If
        If q(8)<>"" Then AwardCaption q(8),"Hall",3
    End If
End Sub

' One native video strip and one label. FlexDMD animates the two ends independently
' of the table timer. The script touches actors only at handoff, update or expiry.
' The Studio actor creates its lane under its existing render lock. A temporary
' caption can disappear without moving the film, amount or collected trophies.
Sub SeatFilm(ByVal display,ByVal g,ByVal kind,ByVal entryMs)
    Dim band
    On Error Resume Next
    Err.Clear
    Set band=display.NewVideo("FilmLane","hp-display/scenes/Award" & kind & ".gif")
    band.SetBounds 0,0,256,14: band.Loop=(kind<>"Hall")
    If Err.Number=0 Then g.AddActor band
    If Err.Number=0 Then
        PositionFilm g,True,entryMs
    Else
        RuleLog "choreo","lane unavailable " & kind
    End If
    Err.Clear
    On Error GoTo 0
End Sub

' FlexDMD animates the short entry once. The second half of the beat is
' stationary. Changing a running total updates text in place without re-entry.
Sub SeatCaption(ByVal label)
    Dim af,move
    On Error Resume Next
    Err.Clear
    Set af=label.ActionFactory
    Set move=af.MoveTo(18,0,DmdBeatMs/2000)
    move.Ease=8 ' cubic out, no bounce
    If Err.Number=0 Then
        label.Y=-8
        label.AddAction move
        If Err.Number<>0 Then label.Y=0
    End If
    Err.Clear
    On Error GoTo 0
End Sub

Function FilmLaneVisible()
    Dim name
    FilmLaneVisible=False
    If visualScene<>"" Then
        name="DmdScene"
    ElseIf hxPanel<>"" Then
        name="HorcruxPanel"
    Else
        Exit Function
    End If
    If hpDisplay.Stage.HasChild(name) Then FilmLaneVisible=hpDisplay.Stage.GetGroup(name).HasChild("FilmLane")
End Function

' Fallback for unseated clips and older display packages.
Sub AwardInset(ByVal active)
    Dim g
    If visualScene="" And hxPanel="" Then Exit Sub
    If visualScene<>"" Then
        If Not hpDisplay.Stage.HasChild("DmdScene") Then Exit Sub
        Set g=hpDisplay.Stage.GetGroup("DmdScene")
    Else
        If Not hpDisplay.Stage.HasChild("HorcruxPanel") Then Exit Sub
        Set g=hpDisplay.Stage.GetGroup("HorcruxPanel")
    End If
    If g.HasChild("FilmLane") Then Exit Sub
    PositionFilm g,active,-1
End Sub

' The live amount takes the last quarter of its authored entry beat.
' Its visibility action stays on the Studio timeline, even for long reveals.
Sub SeatAmount(ByVal actor,ByVal entryMs)
    Dim af,move,seq,rest
    If entryMs<=0 Then Exit Sub
    On Error Resume Next
    Err.Clear
    rest=actor.Y
    Set af=actor.ActionFactory
    Set seq=af.Sequence()
    seq.Add af.Wait(entryMs/1000)
    Set move=af.MoveTo(actor.X,rest,DmdBeatMs/4000)
    move.Ease=8
    seq.Add move
    If Err.Number=0 Then
        actor.Y=rest+4
        actor.AddAction seq
        If Err.Number<>0 Then actor.Y=rest
    End If
    Err.Clear
    On Error GoTo 0
End Sub

Sub PositionFilm(ByVal g,ByVal active,ByVal entryMs)
    Dim clip,y,h,a,name,idx
    If Not g.HasChild("DmdSceneClip") Then Exit Sub
    Set clip=g.GetVideo("DmdSceneClip")
    y=0: h=70
    If active Then y=14: h=56
    If active And g.Height=39 Then y=13: h=39
    clip.Scaling=4
    clip.SetBounds 0,y,256,h
    For Each name In Array("Value_2","Value_3","Award_2","Bonus_2","Progress_4")
        If g.HasChild(name) Then
            Set a=g.GetLabel(name)
            If active Then
                If Not g.HasChild("FilmLane") Then awSavedY=a.Y
                a.Y=MinValue(20,Round(7+0.8*a.Y))
                If g.Height=39 Then a.Y=-3
                If entryMs>0 Then SeatAmount a,entryMs
            Else
                a.Y=awSavedY
            End If
        End If
    Next
    If Left(hxPanel,7)="Horcrux" And g.Name="HorcruxPanel" Then
        idx=0
        For Each name In Array("Diary","Ring","Locket","Cup","Diadem","Harry","Nagini")
            If g.HasChild(name) Then
                Set a=g.GetImage(name)
                a.SetBounds 10+35*idx,y+Round(h*41/70),26,Round(h*26/70)
            End If
            idx=idx+1
        Next
    End If
End Sub

Sub AwardHide()
    On Error Resume Next
    If IsObject(awPlate) Then
        If awGeneration=hpGeneration And hpDisplayReady Then
            hpDisplay.LockRenderThread
            If hpDisplay.Stage.HasChild("AwardRibbon") Then
                If awFilm=visualScene And awPanel=hxPanel Then AwardInset False
                hpDisplay.Stage.RemoveActor awPlate
            End If
            hpDisplay.UnlockRenderThread
        End If
    End If
    Set awPlate=Nothing: Set awLabel=Nothing: Set awFace=Nothing
    awLine="": awLayer="": awUntil=0
    Err.Clear
    On Error GoTo 0
End Sub

Sub AwardReset()
    FxReset
    If awUntil>0 Then AwardHide
    awPending=Empty: awNext=Empty: awReview=0
    awActive=False: awRipple=False: awVoiceUntil=0
End Sub

Sub AwardCaption(ByVal text,ByVal kind,ByVal beats)
    Dim untilMs
    If text="" Or ended Or waitingForStart Or TurnCardActive() Then Exit Sub
    untilMs=GameTime+beats*DmdBeatMs
    If Not AwardSpace() Then
        If IsArray(awPending) Then AwardTrace "supersede " & awPending(0)
        awPending=Array(text,kind,untilMs,skillTurn,hpGeneration)
        awReview=GameTime+100: awActive=True
        AwardTrace "wait " & text
        Exit Sub
    End If
    awPending=Empty
    AwardPaint UCase(text),kind,untilMs
End Sub

Function AwardSpace()
    AwardSpace=False
    If infoSide<>0 Or pgOwner="duel" Or shopSelecting Or ended Then Exit Function
    If PostBallId()<>"" Or TurnCardActive() Then Exit Function
    If visualScene="BallSaved" Or visualScene="ShootAgain" Then Exit Function
    AwardSpace=FilmAdmitted("AwardRibbon")
End Function

Sub AwardPaint(ByVal text,ByVal kind,ByVal untilMs)
    Dim layer,video,bg,locked,problem,seated
    layer=visualScene & "/" & hxPanel
    If awUntil>0 And (awLayer<>layer Or kind<>awKind Or hpGeneration<>awGeneration) Then AwardHide
    awCheckAt=GameTime+100: awFilm=visualScene: awPanel=hxPanel
    awTurn=skillTurn: awLayer=layer: awActive=True: awGeneration=hpGeneration
    awUntil=untilMs: awKind=kind
    If Len(text)>35 Then text=Left(text,35)
    If text=awLine Then Exit Sub
    awLine=text
    AwardTrace "ribbon " & kind & " " & text & " over " & layer
    If Not hpDisplayReady Then Exit Sub
    On Error Resume Next
    Err.Clear
    hpDisplay.LockRenderThread
    locked=(Err.Number=0)
    If Not locked Then Err.Clear: Exit Sub
    If Not hpDisplay.Stage.HasChild("AwardRibbon") Then
        seated=FilmLaneVisible()
        If Not seated Then
            AwardInset True
            If Err.Number<>0 Then RuleLog "choreo","inset error " & Err.Description: Err.Clear
        End If
        Set awPlate=hpDisplay.NewGroup("AwardRibbon")
        awPlate.SetBounds 0,0,256,14: awPlate.Clip=True
        If visualScene="" And hxPanel="" And hallLive Then awPlate.Y=24
        If Not seated Then
            Set bg=hpDisplay.NewFrame("Velvet")
            bg.SetBounds 0,0,256,14: bg.Fill=True: bg.Thickness=0: bg.FillColor=RGB(13,6,26)
            awPlate.AddActor bg
            Set video=hpDisplay.NewVideo("AwardSeal","hp-display/scenes/Award" & kind & ".gif")
            If Err.Number=0 Then
                video.SetBounds 0,0,256,14: video.Loop=(kind<>"Hall"): awPlate.AddActor video
            Else
                RuleLog "choreo","missing seal " & kind
                Err.Clear
            End If
        End If
        Set awFace=hpDisplay.NewFont("FlexDMD.Resources.udmd-f6by12.fnt",RGB(255,240,185),vbBlack,0)
        Set awLabel=hpDisplay.NewLabel("AwardText",awFace,text)
        awLabel.AutoPack=False: awLabel.Alignment=4: awLabel.SetBounds 18,0,220,13
        awPlate.AddActor awLabel
        SeatCaption awLabel
        hpDisplay.Stage.AddActor awPlate
    Else
        awLabel.Text=text
    End If
    If Err.Number<>0 Then problem=Err.Description
    Err.Clear
    hpDisplay.UnlockRenderThread
    On Error GoTo 0
    If problem<>"" Then
        RuleLog "choreo","error " & problem
        AwardHide
    End If
End Sub

Sub AwardAdvance()
    Dim q
    If awUntil>0 Then
        If GameTime>=awUntil Or ended Or skillTurn<>awTurn Or hpGeneration<>awGeneration Then
            AwardHide
        ElseIf awFilm<>visualScene Or awPanel<>hxPanel Then
            If AwardSpace() And awUntil-GameTime>=DmdBeatMs And visualScene="" Then
                AwardPaint awLine,awKind,awUntil
            Else
                AwardHide
            End If
        ElseIf GameTime>=awCheckAt Then
            awCheckAt=GameTime+100
            If Not AwardSpace() Then AwardHide
        End If
    End If
    If IsArray(awPending) And GameTime>=awReview Then
        q=awPending
        If GameTime>q(2)-DmdBeatMs Or skillTurn<>q(3) Or ended Or hpGeneration<>q(4) Then
            AwardTrace "expired " & q(0)
            awPending=Empty
        ElseIf AwardSpace() Then
            awPending=Empty
            AwardPaint UCase(q(0)),q(1),q(2)
        Else
            awReview=GameTime+100
        End If
    End If
    awActive=(awUntil>0 Or IsArray(awPending))
End Sub
