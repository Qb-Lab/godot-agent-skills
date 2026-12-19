"""Puts finished art in place of every stand-in of the fixture, as art items would: a sprite of
its own picture for the player, the enemy, the coin and the crate, a sprite for the platform, and a
spark made with a picture. Run on a copy: python finish.py <project folder>."""
import os
import sys

root = sys.argv[1]


def edit(rel, pairs):
    path = os.path.join(root, *rel.split("/"))
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    for old, new in pairs:
        if old not in text:
            raise SystemExit("%s has no %r" % (rel, old))
        text = text.replace(old, new)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


edit("level.tscn", [
    ('[ext_resource type="PackedScene" path="res://actors/crate.tscn" id="6"]',
     '[ext_resource type="PackedScene" path="res://actors/crate.tscn" id="6"]\n'
     '[ext_resource type="Texture2D" path="res://art/player.svg" id="8"]\n'
     '[ext_resource type="Texture2D" path="res://art/enemy.svg" id="9"]'),
    ("load_steps=8", "load_steps=10"),
    ('[node name="Body" type="ColorRect" parent="Player" groups=["placeholder"]]\noffset_right = 28.0\noffset_bottom = 44.0\ncolor = Color(0.91, 0.41, 0.23, 1)',
     '[node name="Body" type="Sprite2D" parent="Player"]\ntexture = ExtResource("8")'),
    ('[node name="Shape" type="Polygon2D" parent="Enemy"]\ncolor = Color(0.55, 0.23, 0.27, 1)\npolygon = PackedVector2Array(0, 0, 32, 0, 32, 32, 0, 32)',
     '[node name="Shape" type="Sprite2D" parent="Enemy"]\ntexture = ExtResource("9")'),
    ('[node name="Coin" type="Sprite2D" parent="."]\nposition = Vector2(400, 300)\ntexture = ExtResource("1")',
     '[node name="Coin" type="Sprite2D" parent="."]\nposition = Vector2(400, 300)\ntexture = ExtResource("9")'),
    ('[node name="Platform" type="Node2D" parent="."]\nposition = Vector2(800, 450)\nscript = ExtResource("3")',
     '[node name="Platform" type="Sprite2D" parent="."]\nposition = Vector2(800, 450)\ntexture = ExtResource("2")'),
])
edit("actors/crate.tscn", [
    ('[gd_scene format=3]', '[gd_scene load_steps=2 format=3]\n\n[ext_resource type="Texture2D" path="res://art/ground.svg" id="1"]'),
    ('[node name="Visual" type="Polygon2D" parent="."]\ncolor = Color(0.6, 0.45, 0.25, 1)\npolygon = PackedVector2Array(0, 0, 40, 0, 40, 40, 0, 40)',
     '[node name="Visual" type="Sprite2D" parent="."]\ntexture = ExtResource("1")'),
])
edit("actors/spawner.gd", [
    ('\tvar spark := ColorRect.new()\n\tspark.name = "Spark"\n\tspark.color = Color("#ffd23f")\n\tspark.size = Vector2(12, 12)',
     '\tvar spark := Sprite2D.new()\n\tspark.name = "Spark"\n\tspark.texture = load("res://art/enemy.svg")'),
])
os.remove(os.path.join(root, "actors", "platform.gd"))
edit(".anticrunch/assets.json", [('"path": "art/player.png"', '"path": "art/player.svg"')])
