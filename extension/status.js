export const API_VERSION = 1;

/**
 * Parse the output of `g6-output status --json`.
 *
 * `outdated` is true when the text is not a report in the format this widget
 * understands, which means the CLI and the widget come from different releases.
 */
export function parseStatus(text) {
    let report = null;
    try {
        report = JSON.parse(text);
    } catch (error) {
        report = null;
    }

    const outdated = report === null || report.api !== API_VERSION;
    const known = !outdated && report.connected === true;

    return {
        outdated,
        connected: known,
        output: known && typeof report.output === 'string' ? report.output : '',
        direct: known && typeof report.direct === 'boolean' ? report.direct : null,
        error: known && typeof report.error === 'string' ? report.error : '',
    };
}
