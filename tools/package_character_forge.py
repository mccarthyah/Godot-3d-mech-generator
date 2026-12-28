"""Build a standalone addon from the studio's actual generator sources."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
ADDON = "addons/character_forge/"
RUNTIME = ADDON + "runtime/"
# Studio panels, cameras, save slots and sprite bakers stay in the studio project.
MODULES = {
    "": """avatar_details avatar_motion capes character character_looks character_params
           face_geometry facial_hair footwear gloves headwear material_factory mesh_factory
           natural_face outfits palettes soldier_gear wardrobe_catalog wardrobe_parts""",
    "alien/": "alien design tissue",
    "mech/": "mech mech_chassis mech_equipment mech_materials mech_params mech_transform",
    "creature/": """chitin_shell definition element_fx organic_skin quadruped scale_displacement
                   fur/shell_fur""",
}


def build(output: Path) -> None:
    scripts = [ROOT / "scripts" / folder / (name + ".gd")
               for folder, names in MODULES.items() for name in names.split()]
    classes = [name for path in scripts for name in re.findall(
        r"^class_name (\w+)", path.read_text(encoding="utf8"), re.MULTILINE)]
    # Do not rewrite string literals, animation paths or comments. Names like
    # Character and Mech are frequently already used by the host game.
    token = re.compile(r'''(?m)"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|#.*|\b(''' +
                       "|".join(classes) + r")\b")

    def portable(path: Path) -> bytes:
        if path.suffix != ".gd":
            return path.read_bytes()
        text = path.read_text(encoding="utf8")
        text = token.sub(lambda m: "Forge" + m[1] if m[1] else m[0], text)
        for source in ("scripts/", "assets/mech/", "textures/creature/"):
            text = text.replace("res://" + source, "res://" + RUNTIME + source)
        return text.encode("utf8")

    runtime = scripts + [ROOT / "scripts/creature/fur/shell.gdshader",
                         ROOT / "scripts/creature/fur/LICENSE.txt",
                         ROOT / "assets/mech/industrial_mech_rigged.glb"]
    runtime.extend(sorted((ROOT / "textures/creature").glob("*.png")))
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w", ZIP_DEFLATED) as archive:
        for file in sorted((ROOT / ADDON).iterdir()):
            if file.is_file() and file.suffix in (".gd", ".cfg", ".md", ".json", ".uid", ".tscn", ".gdshader"):
                archive.writestr(ADDON + file.name, portable(file))
        for file in runtime:
            archive.writestr(RUNTIME + file.relative_to(ROOT).as_posix(), portable(file))
    print(output)


if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/CharacterForge.zip")
