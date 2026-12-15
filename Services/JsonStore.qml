import Quickshell.Io

// Only a missing file permits a first write. Never repair malformed JSON by
// serializing the current UI state over the user's original document.
FileView {
    id: store

    required property string filePath
    property var directoryStatus: StoreDirectories.configStatus
    property bool arrayRoot: false
    // Return a diagnostic before consumers can observe a writable document.
    property var validateDocument: null
    property bool writable: false
    property string failure: ""
    readonly property string errorDetails: failure ? filePath + ": " + failure : ""
    signal documentLoaded(var document, bool missing)
    signal readFailed(string reason)

    path: directoryStatus === 0 ? filePath : ""
    atomicWrites: true
    blockWrites: true
    printErrors: false

    function reject(reason) {
        writable = false;
        failure = String(reason);
        console.warn("Cannot load", filePath, failure);
        readFailed(failure);
    }

    function accept(document, missing) {
        failure = "";
        writable = true;
        documentLoaded(document, missing);
    }

    onDirectoryStatusChanged: {
        if (directoryStatus !== null && directoryStatus !== 0)
            reject("Cannot prepare directory (exit " + directoryStatus + ")");
    }
    onLoaded: {
        let document;
        try {
            document = JSON.parse(text());
            if (document === null || typeof document !== "object" || Array.isArray(document) !== arrayRoot)
                throw new Error("Invalid JSON document type");
            if (validateDocument) {
                const problem = validateDocument(document);
                if (problem)
                    throw new Error(problem);
            }
        } catch (error) {
            reject(error);
            return;
        }
        accept(document, false);
    }
    onLoadFailed: error => {
        if (directoryStatus !== 0)
            return;
        if (error === FileViewError.FileNotFound)
            accept(arrayRoot ? [] : {}, true);
        else
            reject(FileViewError.toString(error));
    }
    onSaveFailed: error => {
        failure = FileViewError.toString(error);
        console.warn("Cannot save", filePath, failure);
    }
    onSaved: failure = ""
}
