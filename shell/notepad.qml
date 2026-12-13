//@ pragma AppId cornice-notepad
import QtQuick
import Quickshell
import Quickshell.Io
import "notepad"

// Entry point of the notepad, which runs as its own Quickshell process
// (`qs -p <shell>/notepad.qml`) so an editor problem can never take the bar
// down. Started by `cornice notepad`; the window hides instead of quitting,
// so opening it again is instant and nothing is lost.
ShellRoot {
    NotepadWindow {
        id: notepad
    }

    IpcHandler {
        target: "notepad"

        function toggle(): void { notepad.toggle(); }
        function present(): void { notepad.present(); }
        function open(path: string): void { notepad.openPath(path); }
        function newNote(): void { notepad.present(); notepad.newNote(); }
    }
}
