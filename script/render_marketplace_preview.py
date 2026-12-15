#!/usr/bin/python3
"""Render marketplace art with sample data or an approved player screenshot.

PySide6/Cairo are dev-only; capture inputs are not copied to the repository.
"""
import os
from pathlib import Path
import sys
import subprocess
import tempfile
import argparse

os.environ.update(QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='generic',
                  QT_QUICK_CONTROLS_STYLE='Basic', QT_QUICK_BACKEND='software')
from PySide6.QtCore import QTimer, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow

ROOT = Path(__file__).resolve().parents[1]


def dance_gif():
    import cairo
    from generate_llama_frames import SIZE, COUNT, DANCES, render, phase, Rsvg
    glyph = Rsvg.Handle.new_from_file(str(ROOT / 'assets/llama.svg'))
    with tempfile.TemporaryDirectory(prefix='omagawd-dances-') as directory:
        for index in range(COUNT):
            surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, SIZE[0]*DANCES, SIZE[1])
            context = cairo.Context(surface)
            context.set_source_rgb(26/255, 27/255, 38/255)
            context.paint()
            for dance in range(DANCES):
                context.save()
                context.translate(dance*SIZE[0], 0)
                render(context, glyph, dance, phase(dance,index))
                context.restore()
            surface.write_to_png(str(Path(directory)/f'frame-{index:02d}.png'))
        subprocess.run(['ffmpeg','-v','error','-y','-framerate','30','-i',str(Path(directory)/'frame-%02d.png'),
            '-filter_complex','split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a',
            '-loop','0',str(ROOT/'assets/llama-dances.gif')],check=True)


def main():
    parser = argparse.ArgumentParser()
    scene = parser.add_mutually_exclusive_group()
    scene.add_argument('--radio', action='store_const', dest='scene', const='radio', help='Render sample radio discovery')
    scene.add_argument('--library', action='store_const', dest='scene', const='library', help='Render the sample music library')
    scene.add_argument('--screenshot', type=Path, help='Use an approved player screenshot in the main promo')
    parser.set_defaults(scene='marketplace')
    parser.add_argument('--output', type=Path, help='Render to this path instead of the repository preview')
    args = parser.parse_args()
    if args.screenshot and not args.screenshot.is_file():
        parser.error('--screenshot requires an existing image')
    output = args.output or (ROOT / 'preview.png' if args.scene == 'marketplace'
                             else ROOT / 'assets' / f'{args.scene}-preview.png')
    os.environ['QT_SCALE_FACTOR'] = '1' if args.scene == 'marketplace' else '2'
    with tempfile.TemporaryDirectory(prefix='omagawd-art-') as directory:
        modules = Path(directory) / 'qs'
        for name in ('Commons','Ui'): (modules / name).mkdir(parents=True)
        (modules/'Commons/qmldir').write_text('module qs.Commons\nsingleton Color 1.0 Color.qml\nsingleton Style 1.0 Style.qml\n')
        (modules/'Commons/Color.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property color foreground: "#c0caf5"; property color background: "#1a1b26"; property color accent: "#7aa2f7"; property color urgent: "#f7768e" }')
        style = 'pragma Singleton\nimport QtQuick\nQtObject { property var font: ({family: "monospace", bodySmall: 13, body: 14, icon: 16, caption: 11, title: 16, display: 26}); property int cornerRadius: 0; property color normalFill: "#24283b"; property color selectedFill: "#333a53"; property color hoverFill: "#292e42"; property color pressedFill: "#333a53"; function space(n) { return n } function normalBorderFor(a,b) { return "#545c7e" } }'
        (modules/'Commons/Style.qml').write_text(style)
        (modules/'Ui/qmldir').write_text('module qs.Ui\nTextField 1.0 TextField.qml\nPanelToolTip 1.0 PanelToolTip.qml\n')
        (modules/'Ui/TextField.qml').write_text('import QtQuick\nimport QtQuick.Controls as C\nimport qs.Commons as Theme\nC.TextField { property real verticalPadding: 5; property bool password: false; echoMode: password ? TextInput.Password : TextInput.Normal; implicitHeight: 30; font.family: "monospace"; font.pixelSize: 13; color: Theme.Color.foreground; placeholderTextColor: "#949dc7"; background: Rectangle { color: Theme.Style.normalFill; border.color: "#545c7e" } }')
        (modules/'Ui/PanelToolTip.qml').write_text('import QtQuick.Controls as C\nC.ToolTip {}')
        application = QGuiApplication(sys.argv)
        engine = QQmlApplicationEngine()
        properties = {'scene': args.scene}
        if args.screenshot:
            properties['playerScreenshot'] = QUrl.fromLocalFile(str(args.screenshot.resolve()))
        engine.setInitialProperties(properties)
        warnings = []
        engine.warnings.connect(lambda errors: warnings.extend(error.toString() for error in errors))
        engine.addImportPath(directory)
        engine.load(QUrl.fromLocalFile(str(ROOT / 'script' / 'marketplace_preview.qml')))
        if not engine.rootObjects(): raise RuntimeError('Preview failed to load')
        failures = []
        def capture():
            try:
                image = engine.rootObjects()[0].grabWindow()
                if warnings:
                    raise RuntimeError('Preview has QML warnings:\n' + '\n'.join(dict.fromkeys(warnings)))
                if image.isNull() or not image.save(str(output)):
                    raise RuntimeError('Could not save preview')
            except Exception as exc:
                failures.append(exc)
            finally:
                application.quit()
        QTimer.singleShot(400, capture)
        application.exec()
        if failures: raise failures[0]
    if args.scene == 'marketplace' and not args.screenshot and not args.output:
        dance_gif()


if __name__ == '__main__': main()
