// Lumo context menus (design screens 120-125, 132-134).
chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({id:'lumo-save',title:'Save to Lumo links',contexts:['page','link']});
  chrome.contextMenus.create({id:'lumo-ask',title:'Ask Lumo Agent about selection',contexts:['selection']});
  chrome.contextMenus.create({id:'lumo-copy-md',title:'Copy selection as Markdown',contexts:['selection']});
  chrome.sidePanel?.setPanelBehavior({openPanelOnActionClick:true});
});
chrome.contextMenus.onClicked.addListener(async (info, tab) => {
  if (info.menuItemId === 'lumo-save') {
    const {links=[]} = await chrome.storage.local.get({links:[]});
    links.unshift({title: tab?.title || info.linkUrl || info.pageUrl, url: info.linkUrl || info.pageUrl});
    await chrome.storage.local.set({links: links.slice(0,50)});
  }
  if (info.menuItemId === 'lumo-ask' && tab?.windowId) chrome.sidePanel?.open({windowId: tab.windowId});
});
