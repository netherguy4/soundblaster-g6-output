import {parseStatus} from '../extension/status.js';

const status = parseStatus('{"api":1,"connected":true,"output":"speakers","direct":true,"error":null}');
if (status.outdated || status.output !== 'speakers' || status.direct !== true)
    throw new Error(`unexpected status: ${JSON.stringify(status)}`);
