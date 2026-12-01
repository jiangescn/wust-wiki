<script setup lang="ts">
import LinkList from '~/xupt/components/unique/LinkList.vue'
import Link from '~/xupt/components/atomic/Link.vue'
import { campusApps } from '~/data/campus-apps'
const props = defineProps<{ group: keyof typeof campusApps }>()
const links = computed(() => campusApps[props.group])
</script>

<template>
  <div class="xupt-coder not-prose">
    <LinkList :links="links" desc-lines="unset" width="min(100%, 13rem)">
      <template #item="{ item, itemKey }">
        <WikiAndroidDownload v-if="group === 'campus' && itemKey === 'wiki'">
          <template #default="{ triggerEvents }">
            <button type="button" class="app-download-trigger" v-on="triggerEvents">
              <Link card v-bind="item" desc-lines="unset" />
            </button>
          </template>
        </WikiAndroidDownload>
        <Link v-else card v-bind="item" desc-lines="unset" />
      </template>
    </LinkList>
  </div>
</template>

<style scoped>
.app-download-trigger {
  cursor: pointer;
  text-align: left;
  border-radius: 0.5em;
}

:deep(.link.card) {
  margin: 0;
  overflow: visible;
  contain: none;
}

:deep(.link.card img.icon) {
  display: block;
  right: -1px;
  bottom: -1px;
  height: calc(100% + 2px);
  border-radius: 0;
  transform: none;
}

.app-download-trigger :deep(.link.card) {
  width: 100%;
  height: 100%;
}

.app-download-trigger :deep(img.icon) {
  background-color: #2563eb;
}

.app-download-trigger:hover :deep(.link.card),
.app-download-trigger:focus-visible :deep(.link.card) {
  border-color: var(--vp-c-brand-1);
  background-color: var(--vp-c-bg);
  color: var(--vp-c-brand-1);
}

.app-download-trigger:focus-visible {
  outline: 2px solid var(--vp-c-brand-1);
  outline-offset: 3px;
}
</style>
