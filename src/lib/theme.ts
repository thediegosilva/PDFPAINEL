/**
 * Constantes de tema compartilhadas entre o servidor (layout) e o cliente.
 * Ficam fora de arquivos "use client": importar uma constante de um módulo
 * cliente no layout do servidor entrega uma referência de cliente, não o valor.
 */
export type Theme = "light" | "dark";

/** Tema padrão do site: escuro. O claro só é usado se a pessoa escolher pelo botão. */
export const DEFAULT_THEME: Theme = "dark";

/** Script inline executado antes da pintura para evitar "flash" de tema. */
export const THEME_SCRIPT = `(function(){try{var t=localStorage.getItem('fp-theme');if(t!=='light'&&t!=='dark'){t='dark'}document.documentElement.dataset.theme=t}catch(e){document.documentElement.dataset.theme='dark'}})();`;

/** Ativa as animações de entrada só quando há JS (sem JS o conteúdo aparece normalmente). */
export const FX_SCRIPT = `document.documentElement.setAttribute("data-fx","");`;
