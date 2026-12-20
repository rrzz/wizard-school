"""Build a standalone copy of the display layers without starting VPX."""
from pathlib import Path
from io import BytesIO
from PIL import Image
import award_art
import dmd_transitions


def main():
    target=Path(__file__).resolve().parents[1]/'build'/'hp-display'/'scenes'
    target.mkdir(parents=True, exist_ok=True)
    ribbons=award_art.clips()
    overlays=dmd_transitions.clips()
    if len(ribbons)!=9 or len(overlays)!=216:
        raise ValueError("Incomplete display export")
    for name,data in (ribbons | overlays).items():
        with Image.open(BytesIO(data)) as im:
            if name in ribbons:
                if im.size!=(256,14) or im.n_frames!=40:
                    raise ValueError(name)
                for frame in range(im.n_frames):
                    im.seek(frame)
                    im.load()
                    if im.info['duration']!=40:
                        raise ValueError(name)
            else:
                if im.mode!='RGBA' or im.size!=(256,70):
                    raise ValueError(name)
                im.load()
        (target/name).write_bytes(data)
    print(f"Verified {len(ribbons)} ribbons and {len(overlays)} overlay frames in {target}")


if __name__=='__main__':
    main()
