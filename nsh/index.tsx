import { host } from "nsh";
import { readerCapability, type Panel } from "venire-contracts";
import { mountRegisteredUiPanel } from "venire-shell";
import { mountPicker } from "./features/picker/pages/Picker";
import { mountReader } from "./features/reader/pages/Reader";

export { mountPicker } from "./features/picker/pages/Picker";
export { mountReader, Reader } from "./features/reader/pages/Reader";

export function mountRossi() {
  const input = host.params as unknown as Panel | undefined;
  if (input?.component && mountRegisteredUiPanel(input.component)) {
    return;
  }
  const isReader =
    input?.reader !== undefined ||
    (Array.isArray(input?.capabilities) &&
      input.capabilities.includes(readerCapability));
  if (isReader) {
    mountReader();
    return;
  }
  mountPicker();
}
