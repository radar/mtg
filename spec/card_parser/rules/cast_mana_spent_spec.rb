# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When you cast ~, if {C} was spent to cast it, ..." do
  include_context "two player game"

  let(:text) do
    "Parsed Spawn Caster {1}{U}\nCreature — Eldrazi\nWhen you cast ~, if {C} was spent to cast it, create two 0/1 colorless Eldrazi Spawn creature tokens with \"Sacrifice this token: Add {C}.\"\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSpawnCaster)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cast_with(**mana)
    card = Card("Parsed Spawn Caster", owner: p1)
    p1.hand.add(card)
    p1.add_mana(**mana)
    p1.cast(card: card) { |a| a.pay_mana(generic: { mana.keys.first => 1 }, blue: 1) }
    game.stack.resolve!
    game.settle!
    game.stack.resolve!
    game.settle!
  end

  def spawn = p1.creatures.select { _1.name == "Eldrazi Spawn" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes two Eldrazi Spawn when colorless mana was spent" do
    cast_with(colorless: 1, blue: 1)

    expect(spawn.size).to eq(2)
  end

  it "makes none when only coloured mana was spent" do
    cast_with(green: 1, blue: 1)

    expect(spawn.size).to eq(0)
  end
end
