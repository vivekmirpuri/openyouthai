
import type { Timestamp } from "firebase/firestore";

export type User = {
  id: string;
  name: string;
  surnames?: string;
  email: string;
  role: 'Admin' | 'Usuario' | 'Gerente' | 'Joven' | 'Orientador';
  status: 'Activo' | 'Inactivo' | 'Suspended';
  createDate?: string | { toDate: () => Date } | Date;
  avatar: string;
  place?: string;
  authenticationType?: string;
  birthdate?: { toDate: () => Date } | Date;
  checkDisability?: boolean;
  checkPlace?: boolean;
  communitiesToMove?: string[];
  disability?: string;
  educationalLevel?: string;
  idHash?: string;
  lastEducation?: string;
  moveOutside?: string;
  qrCodePath?: string;
  qrImage?: string;
  vocacionalCards?: VocacionalCard[];
  vocacionalCategories?: VocacionalCategory[];
  interests?: string[];
  identifications?: string[];
  removed?: boolean;
  removedAt?: Timestamp;
  // Alta LOGIN v2 (app/lib/ui/screens/registro.dart)
  proyecto?: 'impulsa_centros' | 'impulsa_empleo_joven' | 'ninguno';
  centroIds?: string[];
  municipioId?: string;
  provincia?: string;
  situacion?: string;
  objetivo?: string;
};

/** municipios/{id}: territorio de Impulsa Empleo Joven y lugar de los centros. */
export type Municipio = {
  id: string;
  nombre: string;
  provincia: string;
  ccaa: string;
  proyectos: string[];
};

/** centros/{id}: centro de Impulsa Centros; municipio, provincia y ccaa se copian del suyo. */
export type Centro = {
  id: string;
  nombre: string;
  municipioId: string;
  municipio: string;
  provincia: string;
  ccaa: string;
};

export type VocacionalCard = {
  id: string;
  image: string;
  selected: boolean;
  swipeDirection: string;
  tagName: string;
  vocacionalCategory: string;
  Emoji?: string;
};

export type VocacionalCategory = {
  category: string;
  color: string;
  percentage: number;
  text1: string;
  text2: string;
  text3: string;
  totalSelected: number;
};


export type SecondaryInfo = {
  id: string;
  agentImageUrl: string;
  blackList: string[];
  includeList: string[];
  createdate: Timestamp;
  description: string;
  frequency: string;
  language: string;
  lastScraping: Timestamp;
  metadataGeographicScope: string;
  metadataMunicipality: string;
  metadataProvince: string;
  metadataRegion: string;
  metadataUse: string;
  metadataUserProfile: string;
  name: string;
  pendingUrlsFile: string;
  processed: boolean;
  redirect: boolean;
  scrapedLinksFile: string;
  scrapping: boolean;
  visitedUrlsFile: string;
  web: string;
  updating?: boolean;
  scrapingNotificationSent?: boolean;
};

export type CategoryMap = {
  id: string;
}

export type Message = {
  content: string;
  date: Timestamp;
  quality?: 'like' | 'dislike';
  role: 'user' | 'assistant';
  openAiUsage?: object;
  pineconeUsage?: object;
  responseTimeMs?: number;
};

export type Chat = {
  id: string;
  messages: Message[];
  userId: string;
  // ... potentially other fields
};

export type ReviewListItem = {
  chatId: string;
  pregunta: string;
  respuesta: string;
  reseña: 'Positiva' | 'Negativa';
  date: Timestamp;
  role: User['role'] | 'N/A';
};

export type AnalyticsData = {
  id: string;
  event_date: string;
  country: string;
  region: string;
  city: string;
  device_category: string;
  browser: string;
  sessions: number;
  page_views: number;
  unique_users: number;
  avg_session_duration_seconds: number;
  total_engagement_time_msec: number;
  updatedAt: Timestamp;
};
