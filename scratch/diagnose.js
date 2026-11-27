const fs = require('fs');

function checkFile(file) {
  const content = fs.readFileSync(file, 'utf8');
  const lines = content.split('\n');
  let b = 0, p = 0, br = 0;
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i];
    for (let j = 0; j < l.length; j++) {
      const c = l[j];
      if (c === '{') b++;
      else if (c === '}') b--;
      else if (c === '(') p++;
      else if (c === ')') p--;
      else if (c === '[') br++;
      else if (c === ']') br--;
    }
  }
  console.log(`${file}: braces=${b}, parens=${p}, brackets=${br}`);
}

checkFile('lib/core/services/registration_route_helper.dart');
checkFile('lib/core/widgets/permission_router.dart');
checkFile('lib/features/family_tree/services/family_registration_submit_service.dart');
