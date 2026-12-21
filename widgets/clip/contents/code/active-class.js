// Answers the resource class of the active window ("-" when none). reply() comes from kwin-ask.py.
reply(workspace.activeWindow ? workspace.activeWindow.resourceClass : "-");
