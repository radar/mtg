# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::Trigger, "cast triggers" do
  def parse(text) = described_class.parse(text)

  it "parses 'When you cast ~' into a cast_triggers hook" do
    rule = parse("When you cast ~, draw a card.")
    expect(rule.hook).to eq(:cast_triggers)
    expect(rule.class_base_name).to eq("CastTrigger")
  end

  it "parses mana value lists" do
    rule = parse("Whenever you cast a creature spell with mana value 4, 5, or 6, draw a card.")
    expect(rule.condition).to include("[4, 5, 6].include?(spell.mana_value)")
  end

  it "parses 'or greater'" do
    rule = parse("Whenever you cast a creature spell with mana value 7 or greater, draw three cards.")
    expect(rule.condition).to include("spell.mana_value >= 7")
  end

  it "parses colorless spells" do
    expect(parse("Whenever you cast a colorless spell, draw a card.").condition).to include("spell.colors.empty?")
  end
end
