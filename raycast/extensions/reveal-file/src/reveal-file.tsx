import { Action, ActionPanel, Icon, List } from "@raycast/api";
import { useExec } from "@raycast/utils";
import { homedir } from "os";
import { basename, dirname } from "path";
import { useState } from "react";

const IGNORED = /\/Library\/|\/\.Trash\/|\/node_modules\/|\/\.git\//;

export default function Command() {
  const [query, setQuery] = useState("");

  const { data, isLoading } = useExec("/usr/bin/mdfind", ["-name", query], {
    execute: query.trim().length >= 2,
    keepPreviousData: true,
    parseOutput: ({ stdout }) =>
      stdout
        .split("\n")
        .filter((p) => p && !IGNORED.test(p))
        .slice(0, 100),
  });

  const home = homedir();

  return (
    <List
      isLoading={isLoading}
      onSearchTextChange={setQuery}
      throttle
      searchBarPlaceholder="Gõ tên file (ít nhất 2 ký tự)…"
    >
      {(query.trim().length >= 2 ? (data ?? []) : []).map((path) => (
        <List.Item
          key={path}
          title={basename(path)}
          subtitle={dirname(path).replace(home, "~")}
          icon={{ fileIcon: path }}
          quickLook={{ path }}
          actions={
            <ActionPanel>
              <Action.ShowInFinder title="Mở thư mục chứa file" path={path} />
              <Action.Open title="Mở file" target={path} />
              <Action.OpenWith path={path} shortcut={{ modifiers: ["cmd"], key: "o" }} />
              <Action.ToggleQuickLook shortcut={{ modifiers: ["cmd"], key: "y" }} />
              <Action.CopyToClipboard
                title="Copy đường dẫn file"
                content={path}
                shortcut={{ modifiers: ["cmd", "shift"], key: "c" }}
              />
              <Action.CopyToClipboard
                title="Copy đường dẫn thư mục"
                content={dirname(path)}
                shortcut={{ modifiers: ["cmd", "shift"], key: "d" }}
              />
              <Action.Open
                title="Mở thư mục trong Terminal"
                icon={Icon.Terminal}
                target={dirname(path)}
                application="Terminal"
                shortcut={{ modifiers: ["cmd"], key: "t" }}
              />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
