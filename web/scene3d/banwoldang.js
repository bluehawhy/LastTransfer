// Preserve the first pilot's module entry point for older open game tabs.
import {BANWOLDANG} from './pilot-data.js';
import {districtPilot} from './city-pilot.js';

export {makeMeasuredBlock,pilotArtDescription,pilotLens as banwoldangLens} from './city-pilot.js';
export const verifiedConnection=BANWOLDANG.notice;
export const banwoldang=(world,invalidate,surfaces)=>districtPilot(world,invalidate,surfaces,BANWOLDANG);
