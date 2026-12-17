import type { Metadata } from "next";
import { Marco } from "@/components/marco";

export const metadata: Metadata = {
  title: { default: "Panel administrativo", template: "%s · CRISOY" },
};

export default function LayoutPanel({ children }: { children: React.ReactNode }) {
  return <Marco>{children}</Marco>;
}
