import { createRouter, createWebHistory, createWebHashHistory } from 'vue-router'
import HomeView from '../views/HomeView.vue'
import PeopleView from '../views/PeopleView.vue'
import PersonDetailsView from '../views/PersonDetailsView.vue'
import HistoryView from '../views/HistoryView.vue'
import SettingsView from '../views/SettingsView.vue'

const routerHistory = import.meta.env.MODE === 'android' ? createWebHashHistory() : createWebHistory()

const router = createRouter({
  history: routerHistory,
  routes: [
    { path: '/', redirect: '/home' },
    { path: '/home', name: 'home', component: HomeView },
    { path: '/people', name: 'people', component: PeopleView },
    { path: '/people/:id', name: 'person-details', component: PersonDetailsView },
    { path: '/history', name: 'history', component: HistoryView },
    { path: '/settings', name: 'settings', component: SettingsView },
    { path: '/:pathMatch(.*)*', redirect: '/home' },
  ],
  scrollBehavior() {
    return { top: 0 }
  },
})

export default router
