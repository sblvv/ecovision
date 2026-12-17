"""Единый нормализованный формат ответов API.

Формат одинаков для облачного (Render) и локального режима, поэтому
мобильное приложение работает с обоими серверами одинаково.
"""
from __future__ import annotations

from typing import List, Optional

from pydantic import BaseModel, Field


class ReferenceImage(BaseModel):
    url: str
    thumbnail_url: Optional[str] = None
    organ: Optional[str] = None
    author: Optional[str] = None
    license: Optional[str] = None


class PlantMatch(BaseModel):
    scientific_name: str = Field(description="Научное название без автора")
    scientific_name_full: Optional[str] = Field(None, description="Научное название с автором")
    common_names: List[str] = Field(default_factory=list)
    russian_name: Optional[str] = None
    display_name: str = Field(description="Русское название, если есть, иначе научное")
    genus: Optional[str] = None
    family: Optional[str] = None
    score: float = Field(ge=0.0, le=1.0, description="Уверенность распознавания, 0..1")
    gbif_id: Optional[str] = None
    powo_id: Optional[str] = None
    iucn_category: Optional[str] = None
    images: List[ReferenceImage] = Field(default_factory=list)


class PlantDetail(BaseModel):
    """Характеристика, подтверждённая источником."""

    key: str
    title: str
    value: str
    source: str


class PlantDescription(BaseModel):
    text: str
    source: str
    url: Optional[str] = None


class SourceLink(BaseModel):
    title: str
    url: str


class IdentifyResponse(BaseModel):
    success: bool = True
    best_match: PlantMatch
    alternatives: List[PlantMatch] = Field(default_factory=list)
    description: Optional[PlantDescription] = None
    details: List[PlantDetail] = Field(default_factory=list)
    warnings: List[str] = Field(default_factory=list)
    links: List[SourceLink] = Field(default_factory=list)
    project: str
    remaining_requests: Optional[int] = None
    disclaimer: str


class ErrorBody(BaseModel):
    code: str
    message: str


class ErrorResponse(BaseModel):
    success: bool = False
    error: ErrorBody


class HealthResponse(BaseModel):
    status: str
    version: str
    plantnet_configured: bool
    server_time: str


class Project(BaseModel):
    id: str
    title: str
    description: Optional[str] = None
    species_count: Optional[int] = None


class ProjectsResponse(BaseModel):
    default: str
    projects: List[Project]
