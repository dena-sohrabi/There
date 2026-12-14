import { Action, ActionPanel, Icon, List, open } from "@raycast/api";
import { useEffect, useState } from "react";
import { readFile } from "node:fs/promises";
import { homedir } from "node:os";
import { join } from "node:path";

type Clock = { name: string; city: string; zone: string; group?: string };

function localTime(zone: string, now: Date) {
  const fixed = /^GMT([+-])(\d{2})(\d{2})$/.exec(zone);
  if (fixed) {
    const minutes = (Number(fixed[2]) * 60 + Number(fixed[3])) * (fixed[1] === "+" ? 1 : -1);
    now = new Date(now.getTime() + minutes * 60000);
    zone = "UTC";
  }
  try {
    return now.toLocaleString(undefined, { timeZone: zone, weekday: "short", hour: "numeric", minute: "2-digit" });
  } catch {
    return null;
  }
}

// There is sandboxed, so its snapshot lives in its container.
const file = join(
  homedir(),
  "Library/Containers/pm.there.There/Data/Library/Application Support/Raycast/clocks.json",
);

type Failure = "missing" | "denied";

export default function Command() {
  const [clocks, setClocks] = useState<Clock[]>();
  const [attempt, setAttempt] = useState(0);
  const [now, setNow] = useState(() => new Date());
  const [failed, setFailed] = useState<Failure>();
  useEffect(() => {
    let timer: NodeJS.Timeout;
    let active = true;
    async function refresh() {
      try {
        const data = JSON.parse(await readFile(file, "utf8"));
        if (!Array.isArray(data)) throw new Error();
        if (!active) return;
        setClocks(data);
        setFailed(undefined);
      } catch (error) {
        if (!active) return;
        setClocks([]);
        // macOS asks before one app reads another app's data. Until it's
        // allowed, reads fail with a permission error.
        const code = (error as NodeJS.ErrnoException).code;
        setFailed(code === "EPERM" || code === "EACCES" ? "denied" : "missing");
      }
      setNow(new Date());
      timer = setTimeout(refresh, 60000 - (Date.now() % 60000));
    }
    void refresh();
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [attempt]);

  return (
    <List isLoading={!clocks} searchBarPlaceholder="Search people, groups or cities…">
      {failed === "missing" && (
        <List.EmptyView
          title="Enable Share Clocks with Raycast in There"
          description="Open There’s gear menu, enable sharing, then retry."
          actions={
            <ActionPanel>
              <Action title="Retry" onAction={() => setAttempt(attempt + 1)} />
            </ActionPanel>
          }
        />
      )}
      {failed === "denied" && (
        <List.EmptyView
          title="Allow Raycast to Read There’s Clocks"
          description="macOS blocked access to There’s data. Allow Raycast in System Settings → Privacy & Security, then retry."
          actions={
            <ActionPanel>
              <Action title="Retry" onAction={() => setAttempt(attempt + 1)} />
              <Action
                title="Open Privacy & Security"
                onAction={() => open("x-apple.systempreferences:com.apple.preference.security?Privacy")}
              />
            </ActionPanel>
          }
        />
      )}
      {clocks?.map((clock, index) => {
        const time = localTime(clock.zone, now);
        return (
          <List.Item
            key={index}
            icon={Icon.Clock}
            title={clock.name}
            subtitle={clock.city === clock.name ? undefined : clock.city}
            keywords={[clock.city, clock.group ?? "", clock.zone]}
            accessories={[...(clock.group ? [{ text: clock.group }] : []), { text: time ?? "Unknown zone" }]}
            actions={
              <ActionPanel>
                {time && <Action.CopyToClipboard title="Copy Local Time" content={time} />}
                <Action.CopyToClipboard title="Copy Time Zone" content={clock.zone} />
              </ActionPanel>
            }
          />
        );
      })}
    </List>
  );
}
