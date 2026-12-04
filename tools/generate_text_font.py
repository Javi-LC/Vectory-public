"""Bake the editor's Inter 700 instance. Requires fonttools==4.66.1."""

from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont


def main():
    fonts = Path(__file__).resolve().parents[1] / "apps/vectory/assets/fonts"
    source = TTFont(fonts / "InterVariable.ttf")
    axes = {
        axis.axisTag: 700 if axis.axisTag == "wght" else axis.defaultValue
        for axis in source["fvar"].axes
    }
    instance = instantiateVariableFont(source, axes, inplace=False)
    instance.recalcTimestamp = False
    instance.save(fonts / "InterTextBold.ttf")


if __name__ == "__main__":
    main()
