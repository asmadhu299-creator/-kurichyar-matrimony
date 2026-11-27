const fs = require('fs');

const testFile = fs.readFileSync('test/photo_helper_and_profile_card_test.dart', 'utf8');
const testNames = [];
const regex = /test\('([^']+)'/g;
let m;
while ((m = regex.exec(testFile)) !== null) {
  testNames.push(m[1]);
}

console.log('Total unit tests in photo_helper_and_profile_card_test.dart:', testNames.length);
testNames.forEach((n, idx) => console.log(` ${idx+1}. ${n}`));

