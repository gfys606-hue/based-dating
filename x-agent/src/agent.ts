import { execSync } from "node:child_process";
import { config } from "./config.js";

async function run() {
  console.log("Based X Agent running...");
  console.log(`Posts/day: ${config.postsPerDay}`);
  console.log(`Auto publish: ${config.autoPublish}`);

  execSync("npm run generate", { stdio: "inherit" });

  if (config.autoPublish) {
    for (let i = 0; i < config.postsPerDay; i++) {
      execSync("npm run publish", { stdio: "inherit" });
      if (i < config.postsPerDay - 1) {
        await new Promise(r => setTimeout(r, config.minHoursBetweenPosts * 60 * 60 * 1000));
      }
    }
  } else {
    console.log("Approval mode: drafts were generated but not published.");
  }
}

run().catch(err => {
  console.error(err);
  process.exit(1);
});
