import QtQuick
import qs.Services

Item {
    function pickColor() {
        return ClipboardService.pickColor();
    }

    function startRecord(mode) {
        RecordingService.start(mode, {
                                   "audio": "none",
                                   "fps": 60,
                                   "output": mode === "gif" ? UiPreferences.recordingGifDirectory :
                                                              UiPreferences.recordingVideoDirectory
                               });
    }

    function stopRecord() {
        RecordingService.stop();
    }

    function startAudio(source) {
        return AudioRecordingService.start(source, {
                                               "output": source === "system"
                                                         ? UiPreferences.recordingSystemAudioDirectory :
                                                           UiPreferences.recordingMicrophoneDirectory
                                           });
    }

    function stopAudio() {
        return AudioRecordingService.stop();
    }
}
