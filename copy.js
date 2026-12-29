"use strict";
// A Copy button beside each block of commands. The build of the page compiles this.
for (const snip of navigator.clipboard ? document.querySelectorAll('.snippet') : []) {
    const code = snip.querySelector('code');
    const button = document.createElement('button');
    let reset;
    button.type = 'button';
    button.textContent = 'Copy';
    button.setAttribute('aria-label', 'Copy ' + snip.dataset.label);
    button.setAttribute('aria-live', 'polite');
    button.addEventListener('click', async () => {
        try {
            await navigator.clipboard.writeText(code.textContent);
            button.textContent = 'Copied';
        }
        catch {
            const range = document.createRange();
            range.selectNodeContents(code);
            const selection = window.getSelection();
            selection?.removeAllRanges();
            selection?.addRange(range);
            button.textContent = 'Selected';
        }
        clearTimeout(reset);
        reset = window.setTimeout(() => { button.textContent = 'Copy'; }, 2000);
    });
    snip.append(button);
}
