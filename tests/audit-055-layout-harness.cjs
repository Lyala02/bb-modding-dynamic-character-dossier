// Preventive source constraints derived from installed native CSS. These are
// box/flow budgets and anchor checks, never browser or Coherent acceptance.
const fs = require('fs'), path = require('path'), assert = require('assert');
const root = path.resolve(__dirname, '..');
const vanilla = process.env.DCD_UI_REFERENCE || 'C:/path/to/reference/dossier/vanilla/ui';
const read = file => fs.readFileSync(file, 'utf8');
const own = read(path.join(root, 'mod/ui/mods/dynamic_character_dossier/dossier.css'));
const js = require('./ui-source.cjs').source(root);
function rules(source) {
  const map = new Map();
  for (const block of source.replace(/\/\*[\s\S]*?\*\//g, '').matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
    const declarations = {};
    for (const declaration of block[2].split(';')) {
      const index = declaration.indexOf(':');
      if (index !== -1) declarations[declaration.slice(0, index).trim()] = declaration.slice(index + 1).trim();
    }
    for (const selector of block[1].split(',')) map.set(selector.trim(), Object.assign({}, map.get(selector.trim()), declarations));
  }
  return map;
}
const css = rules(own);
const native = rules([
  'controls/popup_dialog.css', 'controls/list.css', 'controls/dialog.css',
  'screens/character/character_screen.css',
  'screens/character/modules/character_screen_left_panel/character_screen_left_panel_header_module.css',
  'screens/character/modules/character_screen_right_panel/character_screen_right_panel_header_module.css',
  'screens/character/modules/character_screen_right_panel/character_screen_right_panel_module.css'
].map(file => read(path.join(vanilla, file))).join('\n'));
let checks = 0;
function check(value, message) { assert(value, message); checks++; }
function rule(map, selector) { assert(map.has(selector), 'missing source selector: ' + selector); return map.get(selector); }
function rem(value) { if (value === '0') return 0; assert(/^-?(?:\d+\.?\d*|\.\d+)rem$/.test(value), 'expected explicit rem constraint: ' + value); return parseFloat(value); }
function verticalPadding(value) {
  const values = value.split(/\s+/).map(rem);
  return values[0] + (values.length > 2 ? values[2] : values[0]);
}
function positiveBox(value) { return value && value.position === 'relative' && !/flex/.test(value.display || ''); }
const box = rule(css, '.dcd-panel *');
check(box['box-sizing'] === 'border-box' && box['-webkit-box-sizing'] === 'border-box', 'owned content has explicit box sizing in alternate hosts');
check(rule(native, '.character-screen .character-screen-container *')['box-sizing'] === 'border-box', 'installed living host supplies the same box model');
check(rule(native, '.ui-control.dialog *')['box-sizing'] === 'border-box', 'installed archive host supplies the same box model');
const record = rule(css, '.dcd-panel .dcd-personal-stat');
check(record.width === '50%' && record.flex === '0 0 50%' && box['box-sizing'] === 'border-box', 'record pair includes its padding inside two half-width columns');
const slot = rule(css, '.dcd-panel .dcd-medal');
const image = rule(css, '.dcd-panel .dcd-medal-image');
const halo = rule(css, '.dcd-panel .dcd-medal-hover');
check(positiveBox(slot), 'absolute medal artwork is anchored to a positioned non-flex slot');
check(rem(halo.width) <= rem(slot.width) && rem(halo.height) <= rem(slot.height), 'native selection halo fits its actual click slot');
const normalizedVisibleRim = rem(image.width) * 49 / 56;
check(normalizedVisibleRim <= rem(slot.width), 'approved 49px maximum visible rim fits the slot despite transparent PNG overhang');
const art = rule(css, '.dcd-panel .dcd-medal-image');
const sharedArt = rule(css, '.dcd-panel .dcd-medal-hover');
check(sharedArt.transform === sharedArt['-webkit-transform'] && sharedArt.transform === 'translate(-50%, -50%)', 'medal centering retains the native legacy WebKit transform fallback');
check(art.width === art.height, 'owned medal sizing preserves a square source aspect ratio');
const listHost = rule(css, '.dcd-panel .dcd-chronicle');
check(positiveBox(listHost), 'absolute native list is anchored to a positioned non-flex host');
check(rule(css, '.dcd-panel .dcd-chronicle .ui-control.list').position === 'absolute', 'owned list retains installed edge anchoring');
const list = rule(native, '.ui-control.list');
check(['top', 'left', 'right', 'bottom'].every(key => list[key] === '0') && list.height === '100%' && list.width === '100%', 'installed absolute list edges supply a complete viewport box');
check(listHost['min-height'] === '0' && rule(css, '.dcd-panel .dcd-chronicle-shell')['min-height'] === '0', 'both growing column levels can shrink instead of expelling the list');
const textButton = '.character-screen-container .dcd-panel .ui-control.button-2';
const textLabel = rule(css, textButton + ' > .label');
check(positiveBox(rule(css, textButton)), 'compact text buttons share a positioned non-flex native anchor');
check(textLabel.position === 'absolute' && textLabel.top === '50%' && textLabel.transform === 'translateY(-50%)' && textLabel.transform === textLabel['-webkit-transform'],
  'absolute text label aligns around its own centre in the native anchor');
const size = rule(css, textButton)['background-size'].split(/\s+/).map(rem);
const navigationSlot = rule(css, '.dcd-panel .dcd-page-slot');
check(rem(navigationSlot.flex.split(/\s+/)[2]) === size[0] && rem(navigationSlot.height) === size[1], 'secondary tab slot fits its native plate');
const entryBottom = rem(rule(native, '.character-screen-container .right-panel-header-module .buttons-container').top) + rem(rule(css, '.character-screen-container .dcd-header .dcd-entry-slot').height);
check(rem(rule(css, '.dcd-panel').top) > entryBottom, 'vanilla entry and content have a positive vertical gap');
check(rule(css, '.dcd-panel .dcd-heading')['word-wrap'] === 'break-word', 'archived long unbroken names can wrap within the owned heading');

const headerHeight = rem(rule(native, '.ui-control.popup-dialog > .header').height);
const footerHeight = rem(rule(native, '.ui-control.popup-dialog > .footer').height);
for (const [popup, content] of [
  ['.character-screen .ui-control.popup-dialog.dcd-note-popup', '.dcd-note-popup .dcd-note-content'],
  ['.character-screen .ui-control.popup-dialog.dcd-note-popup.is-delete', '.dcd-note-popup.is-delete .dcd-note-content']
]) {
  check(headerHeight + footerHeight + rem(rule(css, content).height) <= rem(rule(css, popup).height), 'note popup flow fits its native header/content/footer frame ' + content);
}
const prefix = '.character-screen .ui-control.popup-dialog.dcd-dismiss-popup';
const content = rule(css, prefix + ' .dismiss-character-container');
const title = rule(css, prefix + ' .dismiss-character-container .title-label');
check(content['margin-top'] === '0' && content['margin-bottom'] === '0', 'augmented dismissal no longer inherits negative native content margins');
check(headerHeight + rem(content.height) + footerHeight <= rem(rule(css, prefix).height), 'augmented dismissal frame reserves complete native footer space');
check(rem(title['line-height']) <= rem(title.height) && title['white-space'] === 'nowrap' && title.overflow === 'hidden' && title['text-overflow'] === 'ellipsis', 'long dismissal caption cannot overflow its row');
const warning = rule(css, prefix + ' .dismiss-character-container > .label');
const retirement = rule(css, prefix + ' .retirement-package');
const reason = rule(css, '.dcd-dismiss-popup .dcd-dismiss-reason');
const caption = rule(css, '.dcd-dismiss-popup .dcd-dismiss-reason > .text-font-medium');
const input = rule(css, '.dcd-dismiss-popup .dcd-note-input-slot');
const message = rule(css, '.dcd-dismiss-popup .dcd-dismiss-message');
const fixedBudget = verticalPadding(content.padding) + rem(title.height) + rem(retirement.height) + rem(retirement['margin-top']) + verticalPadding(reason.padding) + rem(caption['line-height']) + rem(input.height) + rem(input['margin-top']) + rem(message['min-height']) + rem(message['margin-top']);
check(fixedBudget + 3 * rem(warning['line-height']) <= rem(content.height), 'dismissal budget accommodates three warning lines plus every appended field');
check(/result\.children\("\.label"\)\.text\("This brother will permanently leave the company and place his current equipment in the stash\."\)/.test(js), 'brief dismissal warning preserves permanence and is bounded independently of modded name length');
check(rule(css, '.dcd-note-popup .dcd-note-brother').overflow === 'hidden', 'note popup long caption retains a bounded row');
check(rule(css, '.dcd-panel .dcd-note-actions')['flex-wrap'] === 'wrap',
  'two 17rem distinction actions can move to another line in a narrower host instead of overflowing the card');
check(rule(css, '.dcd-panel .dcd-distinction-action-slot')['max-width'] === '100%',
  'a single distinction control is bounded by its card in an alternate host');
console.log('PASS ' + checks + ' layout source checks (installed native CSS budgets and anchors; browser and Coherent geometry pending)');
