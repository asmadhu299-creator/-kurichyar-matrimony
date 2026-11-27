const fs = require('fs');
console.log('assets/images/default_avatar.png exists:', fs.existsSync('assets/images/default_avatar.png'));
console.log('assets/ exists:', fs.existsSync('assets'));
if (fs.existsSync('assets')) console.log('assets content:', fs.readdirSync('assets'));

