<script>
 import Icon from './Icon.svelte';export let label;export let value;export let sub='';export let icon='chart';export let tone='green';
</script>
<div class="nx-metric" class:danger={tone==='red'}><div class="nx-metric-head"><span>{label}</span><i><Icon name={icon} size={19}/></i></div><strong>{value}</strong>{#if sub}<small>{sub}</small>{/if}</div>