<script setup lang="ts">
import type { ContentNavigationItem } from '@nuxt/content'
import type { PopoverProps } from '@nuxt/ui'

const navigation = inject<Ref<ContentNavigationItem[] | null | undefined>>('navigation')
const route = useRoute()
const open = ref(false)
const section = shallowRef<ContentNavigationItem | null>(null)
const menu = useTemplateRef<HTMLElement>('menu')
const backButton = useTemplateRef<HTMLButtonElement>('backButton')
const popoverContent: PopoverProps['content'] & { 'aria-label': string } = {
  align: 'end',
  sideOffset: 8,
  'aria-label': '文章目录',
}

watch(open, (value) => {
  if (value) section.value = null
})
watch(() => route.fullPath, () => { open.value = false })

async function showSection(item: ContentNavigationItem) {
  section.value = item
  await nextTick()
  backButton.value?.focus({ preventScroll: true })
}

async function showCategories() {
  if (!section.value) return
  const path = section.value.path
  section.value = null
  await nextTick()
  menu.value?.querySelector<HTMLButtonElement>(`[data-category="${CSS.escape(path)}"]`)?.focus({ preventScroll: true })
}
</script>

<template>
  <UPopover
    v-model:open="open"
    :content="popoverContent"
    :ui="{ content: 'z-[60] w-56 max-w-[calc(100vw-1rem)]' }"
  >
    <UButton
      type="button"
      aria-label="文章目录"
      :color="route.path === '/articles' ? 'primary' : 'neutral'"
      :variant="open || route.path === '/articles' ? 'soft' : 'ghost'"
      class="order-last gap-1.5 px-2 sm:order-none"
    >
      <UIcon name="i-lucide-menu" class="size-5 sm:hidden" />
      <span class="hidden sm:inline">文章目录</span>
      <UIcon name="i-lucide-chevron-down" class="hidden size-4 transition-transform sm:block" :class="{ 'rotate-180': open }" />
    </UButton>

    <template #content="{ close }">
      <nav ref="menu" aria-label="文章目录" class="wiki-article-menu">
        <Transition
          :name="section ? 'wiki-article-menu-next' : 'wiki-article-menu-back'"
          @before-leave="el => el.setAttribute('inert', '')"
          @before-enter="el => el.removeAttribute('inert')"
        >
          <div v-if="section" :key="section.path" class="wiki-article-menu-pane" @keydown.left.prevent="showCategories">
            <button
              ref="backButton"
              type="button"
              aria-label="返回文章分类"
              class="wiki-article-menu-item wiki-article-menu-return"
              @click="showCategories"
            >
              <UIcon name="i-lucide-chevron-left" class="size-4 shrink-0" />
              {{ section.title }}
            </button>
            <ul :aria-label="section.title">
              <li v-for="page in section.children" :key="page.path">
                <NuxtLink
                  :to="page.path"
                  exact-active-class="wiki-article-menu-current"
                  class="wiki-article-menu-item"
                  :class="{ 'wiki-article-menu-draft': page.status === 'draft' }"
                  @click="close()"
                >{{ page.title }}</NuxtLink>
              </li>
            </ul>
          </div>

          <ul v-else key="categories" class="wiki-article-menu-pane">
            <li v-for="item in navigation" :key="item.path" :class="{ 'sm:hidden': item.path === '/navigation' }">
              <button
                v-if="item.children?.length"
                type="button"
                class="wiki-article-menu-item"
                :data-category="item.path"
                @click="showSection(item)"
              >
                {{ item.title }}
                <UIcon name="i-lucide-chevron-right" class="size-4 shrink-0 text-dimmed" />
              </button>
              <NuxtLink
                v-else
                :to="item.path"
                exact-active-class="wiki-article-menu-current"
                class="wiki-article-menu-item"
                @click="close()"
              >{{ item.title }}</NuxtLink>
            </li>
          </ul>
        </Transition>
      </nav>
    </template>
  </UPopover>
</template>

<style scoped>
.wiki-article-menu {
  display: grid;
  overflow: hidden;
  border-radius: inherit;
}
.wiki-article-menu-pane {
  grid-area: 1 / 1;
  min-width: 0;
  max-height: min(22rem, var(--reka-popover-content-available-height, 22rem));
  padding: .25rem;
  overflow-y: auto;
  overscroll-behavior: contain;
}
.wiki-article-menu-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: .375rem;
  width: 100%;
  min-height: 2rem;
  padding: .25rem .5rem;
  border-radius: .375rem;
  color: var(--ui-text-muted);
  font-size: .875rem;
  line-height: 1.25rem;
  text-align: left;
}
.wiki-article-menu-item:hover { background: var(--ui-bg-elevated); color: var(--ui-text-highlighted); }
.wiki-article-menu-item:focus-visible { outline: 2px solid var(--ui-primary); outline-offset: -2px; }
.wiki-article-menu-return {
  justify-content: flex-start;
  margin-bottom: .25rem;
  font-weight: 600;
  color: var(--ui-text-highlighted);
  background: var(--ui-bg-muted);
}
.wiki-article-menu-current { color: var(--ui-primary); background: var(--ui-bg-elevated); }
.wiki-article-menu-draft, .wiki-article-menu-draft:hover { color: var(--ui-text-dimmed); }
.wiki-article-menu-next-enter-active, .wiki-article-menu-next-leave-active,
.wiki-article-menu-back-enter-active, .wiki-article-menu-back-leave-active {
  transition: transform 180ms cubic-bezier(.2, .7, .3, 1);
}
.wiki-article-menu-next-enter-from, .wiki-article-menu-back-leave-to { transform: translateX(100%); }
.wiki-article-menu-next-leave-to, .wiki-article-menu-back-enter-from { transform: translateX(-100%); }
@media (max-width: 639px) {
  .wiki-article-menu-item { min-height: 2.375rem; }
}
</style>
