import { t } from "@/i18n";

import packageJson from "../../package.json";

const currentYear = new Date().getFullYear();

export const APP_CONFIG = {
  name: "Cyber9",
  version: packageJson.version,
  copyright: `© ${currentYear}, Cyber9.`,
  meta: {
    title: t("Cyber9 — Autonomous Security Assessment Platform"),
    description: t("Locally hosted, multi-agent security assessment and evidence management platform."),
  },
};
