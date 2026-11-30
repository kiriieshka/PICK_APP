import re
from datetime import datetime, timezone
from typing import Literal, Annotated
from uuid import UUID
from pydantic import BaseModel, Field, ConfigDict, field_validator, model_validator

class Strict(BaseModel):
    model_config=ConfigDict(extra='forbid', allow_inf_nan=False)
Text=Annotated[str,Field(min_length=1,max_length=120)]
class Credentials(Strict):
    email: str=Field(max_length=254)
    password: str=Field(min_length=12,max_length=128)
    @field_validator('email')
    @classmethod
    def email_valid(cls,v):
        v=v.strip().lower()
        if not re.fullmatch(r'[^\s@]+@[^\s@]+\.[^\s@]+',v): raise ValueError('Invalid email')
        return v
class Register(Credentials):
    adult: Literal[True]
    profile: "ProfileInput | None" = None
class Email(Strict):
    email: str=Field(max_length=254)
class Token(Strict):
    token: str=Field(min_length=32,max_length=128)
class Reset(Token):
    password: str=Field(min_length=12,max_length=128)
class ProfileInput(Strict):
    name: Text
    nickname: str=Field(default='',max_length=120)
    position: Literal['Guard','Forward','Center','Other']='Guard'
    level: Literal['Beginner','Intermediate','Advanced']='Beginner'
    goals: str=Field(default='',max_length=500)
    age: int=Field(ge=18,le=100)
    height: int|None=Field(default=None,ge=60,le=260)
class ProfileWrite(Strict):
    revision: int=Field(ge=1)
    profile: ProfileInput
class Drill(Strict):
    id: Text
    title: Text
    category: Text
    skill: Text
    difficulty: Literal['Beginner','Intermediate','Advanced']
    minutes: int=Field(ge=1,le=1440)
    target: int=Field(ge=1,le=100000)
    description: str=Field(max_length=4000)
    equipment: str=Field(max_length=500)
    premium: bool=False
class ShotInput(Strict):
    id: UUID
    made: bool
    time: datetime
    x: float|None=Field(default=None,ge=0,le=1)
    y: float|None=Field(default=None,ge=0,le=1)
    source: Literal['manual','manual_corrected','legacy_aggregate']='manual'
    @model_validator(mode='after')
    def coords(self):
        if (self.x is None)!=(self.y is None): raise ValueError('Coordinates must be paired')
        if self.time.tzinfo is None: raise ValueError('Time zone required')
        self.time=self.time.astimezone(timezone.utc)
        return self
class WorkoutInput(Strict):
    id: UUID
    drill: Drill
    started: datetime
    seconds: int=Field(ge=0,le=86400)
    reps: int=Field(ge=0,le=100000)
    shots: list[ShotInput]=Field(max_length=5000)
    visibility: Literal['Private','Teammates & Followers Only','Public']='Private'
    legacy: bool=False
    @model_validator(mode='after')
    def validate_shots(self):
        if self.started.tzinfo is None: raise ValueError('Time zone required')
        self.started=self.started.astimezone(timezone.utc)
        if len({s.id for s in self.shots})!=len(self.shots): raise ValueError('Duplicate shot id')
        return self
class WorkoutWrite(Strict):
    revision: int=Field(ge=0)
    workout: WorkoutInput
