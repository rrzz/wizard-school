"""Scene generator hooks for a Pass 3 source checkout."""
import re


def film_lane(name):
    """Reserve the caption lane for films which can carry a concurrent award."""
    if name.startswith("Mode_"):
        return {"Mode_Trio":"Wand", "Mode_WorldCup":"Snitch", "Mode_Hallows":"Travel",
                "Mode_Battle":"Travel", "Mode_Enemy":"Bolt"}.get(name,"Crest")
    if name.startswith("Pitch"):
        return "Snitch"
    if name.startswith("Bomb") or name in ("TermComplete","HonourExam"):
        return "Potion"
    if name in ("LessonComplete","HonourSpring","HonourPassed","HonourAllYears"):
        return "Hall"
    if name in ("Jackpot","SuperJackpot"):
        return "Bolt"
    if name.startswith("Horcrux") and not name.startswith("HorcruxTurn"):
        return "Knight"
    if name.startswith("Note"):
        return "Book"
    return None


def seat_actor(actors, scene_id):
    lane = film_lane(scene_id)
    if not lane:
        return actors
    start = actors.index("Sub DmdScene_"+scene_id+"(")
    end = actors.index("End Sub",start)
    unlock = actors.rindex("    dmd.UnlockRenderThread",start,end)
    if "SeatFilm dmd,grp," in actors[start:unlock]:
        return actors
    waits = re.findall(r"If (\d+) > 0 Then seq.Add af.Wait\(", actors[start:unlock])
    entry = int(waits[0]) if len(waits)==1 else 0
    return actors[:unlock] + f'    SeatFilm dmd,grp,"{lane}",{entry}\n' + actors[unlock:]
