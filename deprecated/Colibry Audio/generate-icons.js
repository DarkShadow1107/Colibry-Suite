const sharp = require('sharp');
const path = require('path');
const fs = require('fs');

const SVG_PATH = path.join(__dirname, 'lib', 'icons', 'icon.svg');
const RES_BASE = path.join(__dirname, 'android', 'app', 'src', 'main', 'res');

const SIZES = {
  'mipmap-mdpi': 48,
  'mipmap-hdpi': 72,
  'mipmap-xhdpi': 96,
  'mipmap-xxhdpi': 144,
  'mipmap-xxxhdpi': 192,
};

const ADAPTIVE_SIZES = {
  'drawable-mdpi': 108,
  'drawable-hdpi': 162,
  'drawable-xhdpi': 216,
  'drawable-xxhdpi': 324,
  'drawable-xxxhdpi': 432,
};

const LEGACY_SIZES = {
  'mipmap-mdpi': 48,
  'mipmap-hdpi': 72,
  'mipmap-xhdpi': 96,
  'mipmap-xxhdpi': 144,
  'mipmap-xxxhdpi': 192,
};

async function generateIcons() {
  const svgBuffer = fs.readFileSync(SVG_PATH);

  console.log('Generating launcher icons (ic_launcher.png)...');
  for (const [folder, size] of Object.entries(SIZES)) {
    const outDir = path.join(RES_BASE, folder);
    fs.mkdirSync(outDir, { recursive: true });
    const outPath = path.join(outDir, 'ic_launcher.png');
    await sharp(svgBuffer).resize(size, size).png().toFile(outPath);
    console.log(`  ${outPath} (${size}x${size})`);
  }

  console.log('\nGenerating round launcher icons (ic_launcher_round.png)...');
  for (const [folder, size] of Object.entries(SIZES)) {
    const outDir = path.join(RES_BASE, folder);
    const outPath = path.join(outDir, 'ic_launcher_round.png');
    const rounded = await sharp(svgBuffer)
      .resize(size, size)
      .png()
      .toBuffer();
    const mask = Buffer.from(
      `<svg width="${size}" height="${size}"><circle cx="${size/2}" cy="${size/2}" r="${size/2}" fill="black"/></svg>`
    );
    await sharp({
      create: {
        width: size,
        height: size,
        channels: 4,
        background: { r: 0, g: 0, b: 0, alpha: 0 },
      },
    })
      .composite([{ input: rounded, blend: 'dest-in' }])
      .png()
      .toFile(outPath);
    console.log(`  ${outPath} (${size}x${size})`);
  }

  console.log('\nGenerating adaptive icon foreground PNGs...');
  for (const [folder, size] of Object.entries(ADAPTIVE_SIZES)) {
    const outDir = path.join(RES_BASE, folder);
    fs.mkdirSync(outDir, { recursive: true });
    const outPath = path.join(outDir, 'ic_launcher_foreground.png');
    await sharp(svgBuffer).resize(size, size).png().toFile(outPath);
    console.log(`  ${outPath} (${size}x${size})`);
  }

  console.log('\nGenerating legacy icons (ic_launcher_legacy.png)...');
  for (const [folder, size] of Object.entries(LEGACY_SIZES)) {
    const outDir = path.join(RES_BASE, folder);
    const outPath = path.join(outDir, 'ic_launcher_legacy.png');
    await sharp(svgBuffer).resize(size, size).png().toFile(outPath);
    console.log(`  ${outPath} (${size}x${size})`);
  }

  console.log('\nDone!');
}

generateIcons().catch(err => {
  console.error('Error:', err);
  process.exit(1);
});
