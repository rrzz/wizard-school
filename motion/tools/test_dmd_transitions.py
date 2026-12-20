"""Check Pass 3 on the active Windows FlexDMD renderer; no VPX automation required."""
import argparse
from pathlib import Path
import subprocess
import tempfile

from test_rules import ROOT, assemble_script
from dmd_transitions import PAIRS, PULSES, schedule

CASES = r"""
Fresh: shootLane=False: skillOpen=False: ClearDmdScenes
InitHpDisplay
SetHpFontChoice 0
Verify hpDisplayReady,"no FlexDMD"
Verify fxCache.Count=18,"incomplete cached actors"
Dim magicPixels,magicIdx,magicScene,magicName,magicStamp,magicScore
magicPixels=hpDisplay.DmdColoredPixels
Sub MagicFrame(ByVal label,ByVal delay)
    Dim output
    WScript.Sleep delay
    Verify hpDisplay.Stage.HasChild("FilmMagic"),"missing overlay " & label
    magicPixels=hpDisplay.DmdColoredPixels
    Set output=CreateObject("Scripting.FileSystemObject").CreateTextFile(WScript.Arguments(0) & label & ".txt",True)
    output.WriteLine Join(magicPixels,","):output.Close
End Sub
For magicIdx=0 To 1
    ClearDmdScenes: shortSchool=False: schoolFilm=2: lessonNo=8
    StartLesson: lessonStage=3: tryouts=False: role=0: wins=0
    If magicIdx=1 Then wins=cupNeeded-1
    matchUntil=GameTime+30000: snitchShot="under": PitchOpening
    RuleEvent "broom",1
    magicName="Catch"
    If magicIdx=1 Then magicName="Cup"
    magicScore=gameScore
    GameTime=dmdSceneUntil-401: FxAdvance
    Verify Not fxPlaying,"early tail"
    GameTime=GameTime+1: FxAdvance
    Verify fxPlaying And fxIncoming=magicName,"unexpected pair"
    MagicFrame magicName & "Out",330
    GameTime=dmdSceneUntil: AdvanceDmdScenes
    Verify visualScene="LessonComplete" And fxPlaying,"missing incoming scene"
    MagicFrame magicName & "In",60
    GameTime=GameTime+400: FxAdvance
    Verify Not hpDisplay.Stage.HasChild("FilmMagic"),"stuck incoming"
    Verify gameScore=magicScore,"double credit"
Next
ClearDmdScenes: matchUntil=0: schoolPhase="idle"
For Each magicScene In Array("Trio","Enemy","Owls","World Cup","Explore","Battle","Hallows","Finale")
    modeName=magicScene: modeEpoch=GameTime
    DmdStartScene "Mode_" & Replace(modeName," ",""),3,Empty
    Verify fxCue<>"","missing plan " & magicScene
    For Each magicStamp In fxMarks
        GameTime=modeEpoch+magicStamp:FxAdvance
        Verify fxPlaying And fxUntil=GameTime+400,"missed crest " & magicScene
        If magicStamp=fxMarks(0) Then MagicFrame fxPulse,190
        GameTime=fxUntil: FxAdvance
        Verify Not fxPlaying,"stale crest"
    Next
    ClearDmdScenes
Next
modeName=""
DmdStartScene "Jackpot",4,Empty
DmdQueueScene "LessonComplete",4,Empty
GameTime=dmdSceneUntil-400: FxAdvance
Verify fxPlaying And fxIncoming="Gold","missing queued bridge"
MagicFrame "GoldOut",310
GameTime=dmdSceneUntil: AdvanceDmdScenes
Verify visualScene="LessonComplete" And fxPlaying,"queued bridge cut"
ClearDmdScenes
DmdStartScene "Jackpot",4,Empty
DmdQueueScene "LessonComplete",4,Empty
GameTime=dmdSceneUntil-400: FxAdvance
skillTurn=skillTurn+1
GameTime=dmdSceneUntil: AdvanceDmdScenes
Verify Not fxPlaying And visualScene="","wrong-turn handoff"
ClearDmdScenes
modeName="Trio":modeEpoch=GameTime-1000
DmdStartScene "Mode_Trio",3,Empty
Verify Not fxPlaying And fxDue=modeEpoch+1160,"replayed a late crest"
GameTime=fxDue: FxAdvance
Verify fxPlaying,"missed remaining crest"
ClearDmdScenes:modeName=""
For magicIdx=1 To 100
    DmdStartScene "SuperJackpot",4,Empty
    AwardBegin 1
    awOwner=dmdSceneId: awStart=dmdSceneStart
    awNext=Array("LessonComplete",4,Empty,GameTime,skillTurn,awEvent,1,hpGeneration,"")
    AwardEnd
    GameTime=dmdSceneUntil-400: FxAdvance
    Verify fxPlaying And fxIncoming="Prize","jackpot missing"
    If magicIdx=1 Then MagicFrame "PrizeOut",310
    If magicIdx Mod 2=0 Then
        HideFilm "urgent"
    Else
        GameTime=dmdSceneUntil: AdvanceDmdScenes
        Verify fxPlaying,"jackpot follow"
    End If
    ClearDmdScenes
    Verify Not hpDisplay.Stage.HasChild("FilmMagic"),"orphan"
Next
DmdStartScene "BallSaved",5,Empty
Verify fxOwner="" And Not fxPlaying,"save must stay unobstructed"
ClearDmdScenes
DmdStartScene "BombPotion",3,Empty
Verify fxPlaying,"missing potion"
MagicFrame "Brew",70
SetHpFontChoice 1
Verify Not fxPlaying And Not hpDisplay.Stage.HasChild("FilmMagic"),"stale display"
Verify fxCache.Count=18 And fxStage=hpGeneration,"re-prime"
StopHpDisplay
WScript.Echo "TRANSITIONS PASS " & checks
"""


def main():
    from PIL import Image, ImageChops, ImageStat
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path, default=ROOT/"build")
    parser.add_argument("--capture", type=Path)
    args = parser.parse_args()
    assert {effect for _,effect,_ in schedule(ROOT)} == set(PULSES)
    scenes = args.build/"hp-display/scenes"
    for name in [*PAIRS,*PULSES]:
        images = []
        for side in (("Out","In") if name in PAIRS else ("",)):
            for i in range(12):
                with Image.open(scenes/f"FX{name}{side}{i:02}.png") as im:
                    assert im.mode=="RGBA" and im.size==(256,70)
                    images.append(im.getchannel("A"))
        assert not images[0].getbbox() and not images[-1].getbbox()
        if name in PAIRS:
            diff = ImageChops.difference(images[11],images[12])
            assert ImageStat.Stat(diff).mean[0]<25,name
    script = assemble_script(CASES).replace("hpDisplay.Show = True","hpDisplay.Show = False")
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder)/"transitions.vbs"
        path.write_text(script,encoding="ascii")
        result = subprocess.run(["cscript.exe","//nologo",str(path),folder+"/"],cwd=args.build,
                                text=True,capture_output=True,timeout=40)
        if result.returncode or "TRANSITIONS PASS" not in result.stdout:
            raise RuntimeError(result.stdout+result.stderr)
        print(result.stdout.strip())
        for screen in Path(folder).glob("*.txt"):
            pixels = [int(v) for v in screen.read_text().strip().split(",")]
            assert len(pixels)==256*70 and len(set(pixels))>40,screen
            if args.capture:
                args.capture.mkdir(parents=True,exist_ok=True)
                image = Image.new("RGB",(256,70))
                image.putdata([(n&255,n>>8&255,n>>16&255) for n in pixels])
                image.save(args.capture/(screen.stem+".png"))


if __name__=="__main__":
    main()
