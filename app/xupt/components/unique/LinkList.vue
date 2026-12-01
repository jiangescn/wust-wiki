<script setup lang="ts">
import Link from '../atomic/Link.vue'
import type { LinkProps } from '../atomic/Link.vue'

defineProps<{
	links: Record<string, LinkProps>
	width?: string
	descLines?: string | number
}>()
</script>

<template>
<div class="link-list" :style="{ '--col-width': width }">
	<template v-for="item, index in links" :key="index">
		<slot name="item" :item="item" :item-key="index">
			<Link card v-bind="item" :desc-lines />
		</slot>
	</template>
</div>
</template>

<style scoped>
.link-list {
	display: grid;
	grid-template-columns: repeat(auto-fill, minmax(var(--col-width, 11em), 1fr));
	gap: 1em;
	margin: 1em 0;
}

.link.card {
	margin: 0;
}
</style>
