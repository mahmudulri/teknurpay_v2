"""Generates the Quick Recharge widget themes from one spec.

Outputs (do not edit them by hand; edit THEMES below and re-run):
  android/app/src/main/res/drawable/qr_bg_<id>.xml, qr_btn_<id>.xml, qr_go_<id>.xml
  android/app/src/main/kotlin/com/teknurpayapp/woosat/QuickRechargeThemes.kt
  lib/quick_recharge/qr_theme_list.dart

Run from the project root:  python tool/qr_themes_gen.py
Colours are #AARRGGBB. Picture backgrounds live in
android/app/src/main/res/drawable-nodpi/ and assets/widget_bg/ (same file name).
"""
import glob
import os

WHITE = '#FFFFFFFF'

# id, name key, background colours (1-3), border, glossy, picture,
# field, field border, button colours (1-2), button text, pill,
# title, text, muted, dark, popup background (None = same as background)
THEMES = [
    # ---- original flat looks ----
    dict(id='light', bg=['#F7FFFFFF'], field='#FFF1F6FD', fieldBorder='#FFDBE7F6',
         button=['#FF3AA2FF', '#FF005EB4'], buttonText=WHITE, pill='#FFE8F3FF',
         title='#FF005EB4', text='#FF0F172A', muted='#FF94A3B8', dark=False),
    dict(id='dark', bg=['#F20F172A'], border='#FF1E293B', field='#FF1E293B', fieldBorder='#FF334155',
         button=['#FF3AA2FF', '#FF005EB4'], buttonText=WHITE, pill='#FF1E3A5F',
         title='#FF7CC4FF', text='#FFF1F5F9', muted='#FF94A3B8', dark=True),
    dict(id='ocean', bg=['#FF1890FF', '#FF005EB4'], field='#26FFFFFF', fieldBorder='#40FFFFFF',
         button=[WHITE], buttonText='#FF005EB4', pill='#26FFFFFF',
         title=WHITE, text=WHITE, muted='#FFCCE4FF', dark=True),
    dict(id='glass', bg=['#B3FFFFFF'], border='#80FFFFFF', field='#80FFFFFF', fieldBorder='#99FFFFFF',
         button=['#FF3AA2FF', '#FF005EB4'], buttonText=WHITE, pill='#99FFFFFF',
         title='#FF005EB4', text='#FF0F172A', muted='#FF475569', dark=False, popup=['#EBFFFFFF']),
    dict(id='transparent', bg=['#00000000'], field='#59000000', fieldBorder='#40FFFFFF',
         button=['#FF3AA2FF', '#FF005EB4'], buttonText=WHITE, pill='#59000000',
         title=WHITE, text=WHITE, muted='#FFE2E8F0', dark=True, popup=['#D90F172A']),
    dict(id='sunset', bg=['#FF7C3AED', '#FFDB2777'], field='#26FFFFFF', fieldBorder='#40FFFFFF',
         button=[WHITE], buttonText='#FF7C3AED', pill='#26FFFFFF',
         title=WHITE, text=WHITE, muted='#FFFBCFE8', dark=True),

    # ---- glossy gradients ----
    dict(id='aurora', bg=['#FF06B6D4', '#FF3B82F6', '#FF8B5CF6'], gloss=True,
         button=['#FFF472B6', '#FFDB2777'], buttonText=WHITE, muted='#FFE0F2FE'),
    dict(id='sunsetglow', bg=['#FFFB923C', '#FFF43F5E', '#FFA21CAF'], gloss=True,
         button=['#FFFDE047', '#FFF59E0B'], buttonText='#FF7C2D12', muted='#FFFFE4E6'),
    dict(id='emerald', bg=['#FFA3E635', '#FF10B981', '#FF0F766E'], gloss=True,
         button=['#FF38BDF8', '#FF1D4ED8'], buttonText=WHITE, muted='#FFD1FAE5'),
    dict(id='candy', bg=['#FFF9A8D4', '#FFEC4899', '#FF7C3AED'], gloss=True,
         button=['#FF67E8F9', '#FF0891B2'], buttonText=WHITE, muted='#FFFCE7F3'),
    dict(id='neon', bg=['#FF0F172A', '#FF1E1B4B', '#FF312E81'], gloss=True,
         field='#14FFFFFF', fieldBorder='#4D22D3EE', pill='#2622D3EE',
         button=['#FF22D3EE', '#FFA855F7'], buttonText=WHITE,
         title='#FF67E8F9', text='#FFE0F2FE', muted='#FFA5B4FC'),
    dict(id='gold', bg=['#FFFDE68A', '#FFF59E0B', '#FFB45309'], gloss=True,
         field='#59FFFFFF', fieldBorder='#80FFFFFF', pill='#59FFFFFF',
         button=['#FF78350F', '#FF451A03'], buttonText='#FFFDE68A',
         title='#FF451A03', text='#FF3B2300', muted='#FF78350F', dark=False),

    # ---- transparent glossy ----
    dict(id='crystal', bg=['#57FFFFFF', '#24FFFFFF'], border='#80FFFFFF', gloss=True,
         button=['#FF60A5FA', '#FF2563EB'], buttonText=WHITE, muted='#FFF1F5F9',
         popup=['#E61E3A5F', '#E6312E81']),
    dict(id='tint', bg=['#991890FF', '#66005EB4'], gloss=True,
         button=[WHITE], buttonText='#FF005EB4', muted='#FFDBEAFE',
         popup=['#F21890FF', '#F2005EB4']),
    dict(id='smoke', bg=['#A6000000', '#59000000'], gloss=True,
         button=['#FFF472B6', '#FF8B5CF6'], buttonText=WHITE, muted='#FFE5E7EB',
         popup=['#EB111827']),

    # ---- picture backgrounds ----
    dict(id='galaxy', bg=['#FF1A0B4A'], image='qr_img_galaxy', gloss=True,
         button=['#FFA855F7', '#FF6D28D9'], buttonText=WHITE, muted='#FFDDD6FE'),
    dict(id='waves', bg=['#FF0284C7'], image='qr_img_waves', gloss=True,
         button=[WHITE], buttonText='#FF0369A1', muted='#FFE0F2FE'),
    dict(id='bokeh', bg=['#FF7C3AED'], image='qr_img_bokeh', gloss=True,
         button=['#FFFDE047', '#FFF59E0B'], buttonText='#FF7C2D12', muted='#FFFCE7F3'),
    dict(id='mesh', bg=['#FF3B1D6E'], image='qr_img_mesh', gloss=True,
         button=[WHITE], buttonText='#FF7C3AED', muted='#FFF5F3FF'),
    dict(id='mountains', bg=['#FF7E22CE'], image='qr_img_mountains', gloss=True,
         button=['#FFFDE047', '#FFF97316'], buttonText='#FF7C2D12', muted='#FFFFE4E6'),
    dict(id='lines', bg=['#FF1C1917'], image='qr_img_lines', gloss=True,
         button=['#FFFACC15', '#FFCA8A04'], buttonText='#FF1C1917',
         title='#FFFACC15', text='#FFFEF3C7', muted='#FFD6D3D1'),

    # ---- more picture backgrounds ----
    dict(id='forest', bg=['#FF0F2027'], image='qr_img_forest', gloss=True,
         button=['#FFFEF9C3', '#FFFACC15'], buttonText='#FF14532D', muted='#FFD1FAE5'),
    dict(id='dunes', bg=['#FFFB923C'], image='qr_img_dunes', gloss=True,
         field='#59FFFFFF', fieldBorder='#80FFFFFF', pill='#59FFFFFF',
         button=['#FF92400E', '#FF78350F'], buttonText='#FFFDE68A',
         title='#FF78350F', text='#FF431407', muted='#FF7C2D12', dark=False),
    dict(id='skyline', bg=['#FF0F172A'], image='qr_img_skyline', gloss=True,
         button=['#FFFDE68A', '#FFF59E0B'], buttonText='#FF1E1B4B', muted='#FFC7D2FE'),
    dict(id='seasunset', bg=['#FF1E3A8A'], image='qr_img_seasunset', gloss=True,
         button=['#FFFDE047', '#FFFB923C'], buttonText='#FF7C2D12', muted='#FFFFE4E6'),
    dict(id='northern', bg=['#FF020617'], image='qr_img_northern', gloss=True,
         button=['#FF4ADE80', '#FF14B8A6'], buttonText='#FF052E16', muted='#FFBBF7D0'),
    dict(id='snowpeaks', bg=['#FF1E3A8A'], image='qr_img_snowpeaks', gloss=True,
         button=[WHITE], buttonText='#FF1E3A8A', muted='#FFDBEAFE'),
    dict(id='silverlines', bg=['#FF0F172A'], image='qr_img_silverlines', gloss=True,
         button=['#FFF1F5F9', '#FF94A3B8'], buttonText='#FF0F172A',
         title='#FFE2E8F0', text='#FFF8FAFC', muted='#FF94A3B8'),
    dict(id='roselines', bg=['#FF2E1065'], image='qr_img_roselines', gloss=True,
         button=['#FFFDA4AF', '#FFE11D48'], buttonText=WHITE,
         title='#FFFDA4AF', text='#FFFFF1F2', muted='#FFFBCFE8'),
    dict(id='synthwave', bg=['#FF1E1B4B'], image='qr_img_synthwave', gloss=True,
         button=['#FFF0ABFC', '#FFC026D3'], buttonText='#FF1E1B4B', muted='#FFF5D0FE'),
    dict(id='hills', bg=['#FF0369A1'], image='qr_img_hills', gloss=True,
         button=[WHITE], buttonText='#FF166534', muted='#FFE0F2FE'),
    dict(id='lake', bg=['#FF312E81'], image='qr_img_lake', gloss=True,
         button=['#FFF9A8D4', '#FFDB2777'], buttonText=WHITE, muted='#FFE9D5FF'),
    dict(id='blossom', bg=['#FFFBCFE8'], image='qr_img_blossom', gloss=True,
         field='#80FFFFFF', fieldBorder='#99F9A8D4', pill='#80FFFFFF',
         button=['#FFF472B6', '#FFDB2777'], buttonText=WHITE,
         title='#FF9D174D', text='#FF831843', muted='#FFBE185D', dark=False),
    dict(id='lowpoly', bg=['#FF1E1B4B'], image='qr_img_lowpoly', gloss=True,
         button=[WHITE], buttonText='#FF6D28D9', muted='#FFE9D5FF'),
    dict(id='circuit', bg=['#FF022C22'], image='qr_img_circuit', gloss=True,
         button=['#FF6EE7B7', '#FF10B981'], buttonText='#FF022C22',
         title='#FF6EE7B7', text='#FFECFDF5', muted='#FFA7F3D0'),
]

# Defaults for the new colourful looks (light text on a colourful surface).
DEFAULTS = dict(border=None, gloss=False, image=None, field='#33FFFFFF', fieldBorder='#4DFFFFFF',
                pill='#33FFFFFF', title=WHITE, text=WHITE, dark=True, popup=None)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res', 'drawable')
HDR = ('<?xml version="1.0" encoding="utf-8"?>\n'
       '<!-- Generated by tool/qr_themes_gen.py: edit the spec there, not this file. -->\n')
NS = 'xmlns:android="http://schemas.android.com/apk/res/android"'


def fill(colors):
    if len(colors) == 1:
        return f'<solid android:color="{colors[0]}"/>'
    if len(colors) == 2:
        return f'<gradient android:angle="315" android:startColor="{colors[0]}" android:endColor="{colors[1]}"/>'
    return (f'<gradient android:angle="315" android:startColor="{colors[0]}" '
            f'android:centerColor="{colors[1]}" android:endColor="{colors[2]}"/>')


def shape(colors, radius=None, stroke=None, oval=False, ns=True):
    kind = 'oval' if oval else 'rectangle'
    s = f'<shape {NS + " " if ns else ""}android:shape="{kind}">\n    {fill(colors)}\n'
    if radius:
        s += f'    <corners android:radius="{radius}"/>\n'
    if stroke:
        s += f'    <stroke android:width="1dp" android:color="{stroke}"/>\n'
    return s + '</shape>'


def glossy(colors, radius, shine_height, oval=False):
    """Base colour + shine on the upper part + light rim: a glossy button."""
    kind = 'oval' if oval else 'rectangle'
    corners = '' if oval else f'<corners android:topLeftRadius="{radius}" android:topRightRadius="{radius}" ' \
                              f'android:bottomLeftRadius="{radius}" android:bottomRightRadius="{radius}"/>'
    top = '' if oval else f'<corners android:topLeftRadius="{radius}" android:topRightRadius="{radius}"/>'
    return (f'<layer-list {NS}>\n'
            f'    <item>\n        <shape android:shape="{kind}">{fill(colors)}{corners}</shape>\n    </item>\n'
            f'    <item android:gravity="top" android:height="{shine_height}" android:left="3dp" android:right="3dp" android:top="1dp">\n'
            f'        <shape android:shape="{kind}">'
            f'<gradient android:angle="270" android:startColor="#66FFFFFF" android:endColor="#05FFFFFF"/>{top}</shape>\n    </item>\n'
            f'    <item>\n        <shape android:shape="{kind}"><solid android:color="#00000000"/>'
            f'<stroke android:width="1dp" android:color="#59FFFFFF"/>{corners}</shape>\n    </item>\n'
            f'</layer-list>')


def write(name, body):
    with open(os.path.join(RES, name + '.xml'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(HDR + body + '\n')


def argb(c):
    return '0x' + c[1:].upper()


def main():
    themes = [{**DEFAULTS, **t} for t in THEMES]
    for old in glob.glob(os.path.join(RES, 'qr_bg_*.xml')) + glob.glob(os.path.join(RES, 'qr_btn_*.xml')) \
            + glob.glob(os.path.join(RES, 'qr_go_*.xml')):
        os.remove(old)

    for t in themes:
        tid = t['id']
        write(f'qr_bg_{tid}', shape(t['bg'], '26dp', t['border']))
        if t['gloss']:
            write(f'qr_btn_{tid}', glossy(t['button'], '16dp', '20dp'))
            write(f'qr_go_{tid}', glossy(t['button'], None, '22dp', oval=True))
        else:
            write(f'qr_btn_{tid}', shape(t['button'], '16dp'))
            write(f'qr_go_{tid}', shape(t['button'], oval=True))

    # Shine + rim drawn over the whole widget for glossy looks.
    write('qr_gloss', f'<layer-list {NS}>\n'
                      '    <item android:gravity="top" android:height="30dp" android:left="2dp" android:right="2dp" android:top="1dp">\n'
                      '        <shape android:shape="rectangle"><gradient android:angle="270" android:startColor="#4DFFFFFF" android:endColor="#00FFFFFF"/>'
                      '<corners android:topLeftRadius="25dp" android:topRightRadius="25dp"/></shape>\n    </item>\n'
                      '    <item>\n        <shape android:shape="rectangle"><solid android:color="#00000000"/>'
                      '<stroke android:width="1dp" android:color="#4DFFFFFF"/><corners android:radius="26dp"/></shape>\n    </item>\n'
                      '</layer-list>')

    # ---- Kotlin ----
    kt = ['package com.teknurpayapp.woosat', '',
          '// Generated by tool/qr_themes_gen.py: edit the spec there, not this file.', '',
          'object QuickRechargeThemes {',
          '    class Look(',
          '        val bg: Int, val image: Int, val gloss: Boolean, val btn: Int, val go: Int,',
          '        val btnText: Int, val text: Int, val muted: Int, val lightText: Boolean,',
          '    )', '',
          '    fun get(id: String?): Look = when (id) {']
    for t in themes:
        tid = t['id']
        image = f'R.drawable.{t["image"]}' if t['image'] else '0'
        kt.append(f'        "{tid}" -> Look(R.drawable.qr_bg_{tid}, {image}, {str(t["gloss"]).lower()}, '
                  f'R.drawable.qr_btn_{tid}, R.drawable.qr_go_{tid}, {argb(t["buttonText"])}.toInt(), '
                  f'{argb(t["text"])}.toInt(), {argb(t["muted"])}.toInt(), {str(t["dark"]).lower()})')
    kt += ['        else -> get("light")', '    }', '}', '']
    kt_path = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'kotlin', 'com', 'teknurpayapp', 'woosat',
                           'QuickRechargeThemes.kt')
    with open(kt_path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(kt))

    # ---- Dart ----
    def grad(colors):
        cs = ', '.join(f'Color({argb(c)})' for c in colors)
        if len(colors) == 1:
            return f'LinearGradient(colors: [Color({argb(colors[0])}), Color({argb(colors[0])})])'
        return f'LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [{cs}])'

    d = ['// Generated by tool/qr_themes_gen.py: edit the spec there, not this file.',
         "import 'package:flutter/material.dart';", '', "import 'qr_themes.dart';", '',
         'final List<QrTheme> qrThemeList = [']
    for t in themes:
        tid = t['id']
        border = t['border'] or '#00000000'
        image = f"'assets/widget_bg/{t['image']}.png'" if t['image'] else 'null'
        popup = grad(t['popup']) if t['popup'] else 'null'
        d.append(f"  QrTheme(id: '{tid}', nameKey: 'QR_THEME_{tid.upper()}', background: {grad(t['bg'])}, "
                 f"border: Color({argb(border)}), field: Color({argb(t['field'])}), "
                 f"fieldBorder: Color({argb(t['fieldBorder'])}), button: {grad(t['button'])}, "
                 f"buttonText: Color({argb(t['buttonText'])}), pill: Color({argb(t['pill'])}), "
                 f"title: Color({argb(t['title'])}), text: Color({argb(t['text'])}), "
                 f"muted: Color({argb(t['muted'])}), dark: {str(t['dark']).lower()}, "
                 f"glossy: {str(t['gloss']).lower()}, image: {image}, popup: {popup}),")
    d += ['];', '']
    with open(os.path.join(ROOT, 'lib', 'quick_recharge', 'qr_theme_list.dart'), 'w', encoding='utf-8',
              newline='\n') as f:
        f.write('\n'.join(d))
    print(f'{len(themes)} themes generated')


if __name__ == '__main__':
    main()
