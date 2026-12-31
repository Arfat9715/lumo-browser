const q=document.getElementById('q');
document.getElementById('search').addEventListener('submit',e=>{e.preventDefault();const v=q.value.trim();if(!v)return;
location.href=/^https?:\/\//.test(v)||v.includes('.')&&!v.includes(' ')?(v.startsWith('http')?v:'https://'+v):'https://duckduckgo.com/?q='+encodeURIComponent(v);});
document.querySelectorAll('[data-go]').forEach(b=>b.onclick=()=>location.href=b.dataset.go);
document.getElementById('agent').onclick=()=>chrome.sidePanel?.open({windowId:chrome.windows.WINDOW_ID_CURRENT});
document.getElementById('settings').onclick=()=>chrome.runtime.openOptionsPage();
chrome.storage.local.get({links:[]}).then(({links})=>{document.getElementById('links').innerHTML=links.length?links.map(l=>`<p><a href="${l.url}">${l.title}</a></p>`).join(''):'<p style="color:var(--muted)">Right-click a page and choose “Save to Lumo links”.</p>';});
