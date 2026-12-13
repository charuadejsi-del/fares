<script>
 import Icon from './Icon.svelte';
 export let title;export let sub;export let icon='control';export let code='';
</script>
<header class="nx-header"><div class="nx-title"><div class="nx-icon"><Icon name={icon} size={26}/></div><div><div class="nx-kicker" dir="ltr">MY DTF NEXUS / {code}</div><h2>{title}</h2><p>{sub}</p></div></div><div class="nx-actions"><slot/></div></header>