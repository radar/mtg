# frozen_string_literal: true

require "spec_helper"

RSpec.describe "evasion keywords" do
  include_context "two player game"

  def generate(name, text)
    source = Magic::CardGenerator.generate(Magic::CardParser.parse("#{name} {1}{B}\nCreature — Rogue\n#{text}\n2/2\n"))
    TOPLEVEL_BINDING.eval(source) unless Magic::Cards.const_defined?(name.delete(" "))
    Magic::Cards.const_get(name.delete(" "))
  end

  it "parses fear, intimidate, shadow and horsemanship" do
    card_class = generate("Parsed Sneak", "Fear, intimidate, shadow, horsemanship")
    card = Card("Parsed Sneak", owner: p1)
    expect(card_class).to be < Magic::Card
    expect(card).to have_attributes(fear?: true, intimidate?: true, shadow?: true, horsemanship?: true)
  end

  it "parses landwalk" do
    expect(Magic::CardParser::Rules::Keywords.parse("Swampwalk").keywords).to eq(['Keywords::Landwalk.new("Swamp")'])
    expect(Magic::CardParser::Rules::Keywords.parse("Forestwalk, flying").keywords).to eq(['Keywords::Landwalk.new("Forest")', :flying])
  end

  it "counts landwalk cards as fully parseable" do
    text = "Parsed Walker {1}{B}\nCreature — Rogue\nIslandwalk\n2/2\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end
end
