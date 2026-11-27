const fs = require("fs");
const path = require("path");

function walk(dir) {
  let results = [];
  const list = fs.readdirSync(dir);
  list.forEach(file => {
    const fullPath = path.join(dir, file);
    const stat = fs.statSync(fullPath);
    if (stat && stat.isDirectory()) {
      if (file !== "build" && file !== ".git" && file !== ".dart_tool") {
        results = results.concat(walk(fullPath));
      }
    } else if (file.endsWith(".dart")) {
      const content = fs.readFileSync(fullPath, "utf8");
      if (content.includes("kurichiyar_profiles") || content.includes(".collection('profiles')")) {
        results.push(fullPath);
      }
    }
  });
  return results;
}

const files = walk("./lib");
console.log("Found files:", files.length);
files.forEach(f => console.log(" - " + f));

