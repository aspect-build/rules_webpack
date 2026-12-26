import * as sass from 'sass'
console.log(sass.compileString('a { b: 1; }').css)
