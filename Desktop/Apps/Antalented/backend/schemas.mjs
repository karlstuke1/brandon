export const homeBriefSchema = {
  type: "object",
  additionalProperties: false,
  required: ["headline", "subheadline", "body", "status", "quickActions"],
  properties: {
    headline: { type: "string", maxLength: 80 },
    subheadline: { type: "string", maxLength: 120 },
    body: { type: "string", maxLength: 340 },
    status: { type: "string", maxLength: 40 },
    quickActions: {
      type: "array",
      minItems: 4,
      maxItems: 4,
      items: {
        type: "object",
        additionalProperties: false,
        required: ["title", "prompt"],
        properties: {
          title: { type: "string", maxLength: 32 },
          prompt: { type: "string", maxLength: 140 }
        }
      }
    }
  }
};

export const missionsSchema = {
  type: "object",
  additionalProperties: false,
  required: ["missions"],
  properties: {
    missions: {
      type: "array",
      minItems: 3,
      maxItems: 3,
      items: {
        type: "object",
        additionalProperties: false,
        required: [
          "title",
          "whyItMatters",
          "instruction",
          "ritualOpening",
          "successMarker",
          "durationMinutes",
          "difficulty",
          "category"
        ],
        properties: {
          title: { type: "string", maxLength: 60 },
          whyItMatters: { type: "string", maxLength: 180 },
          instruction: { type: "string", maxLength: 240 },
          ritualOpening: { type: "string", maxLength: 80 },
          successMarker: { type: "string", maxLength: 120 },
          durationMinutes: { type: "integer", minimum: 5, maximum: 25 },
          difficulty: { type: "string", enum: ["low", "medium", "high"] },
          category: {
            type: "string",
            enum: ["regulation", "social", "clarity", "discipline", "recovery"]
          }
        }
      }
    }
  }
};

export const quoteSchema = {
  type: "object",
  additionalProperties: false,
  required: ["quote", "attribution", "reflectionPrompt", "mantra"],
  properties: {
    quote: { type: "string", maxLength: 220 },
    attribution: { type: "string", maxLength: 40 },
    reflectionPrompt: { type: "string", maxLength: 140 },
    mantra: { type: "string", maxLength: 60 }
  }
};

export const dossierSchema = {
  type: "object",
  additionalProperties: false,
  required: ["opening", "sections"],
  properties: {
    opening: { type: "string", maxLength: 280 },
    sections: {
      type: "array",
      minItems: 4,
      maxItems: 4,
      items: {
        type: "object",
        additionalProperties: false,
        required: ["title", "body"],
        properties: {
          title: {
            type: "string",
            enum: [
              "Leverage Point",
              "Blind Spot",
              "Social Pattern",
              "Regulation Protocol"
            ]
          },
          body: { type: "string", maxLength: 220 }
        }
      }
    }
  }
};
