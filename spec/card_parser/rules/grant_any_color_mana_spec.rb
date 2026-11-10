# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Eldrazi you control have '{T}: Add one mana of any color.'\"" do
  include_context "two player game"

  let(:text) { "Parsed Path {1}{G}\nEnchantment\nEldrazi you control have \"{T}: Add one mana of any color.\"\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedPath)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets your Eldrazi tap for mana" do
    path = ResolvePermanent("Parsed Path", owner: p1)
    path.create_eldrazi_spawn
    game.settle!
    spawn = p1.creatures.find { _1.name == "Eldrazi Spawn" }

    expect(spawn.activated_abilities.any? { _1.is_a?(Magic::TapManaAbility) }).to be(true)
  end

  it "does not grant it to an opponent's Eldrazi" do
    ResolvePermanent("Parsed Path", owner: p1)
    helper = ResolvePermanent("Birds Of Paradise", owner: p2)
    helper.create_eldrazi_spawn
    game.settle!
    spawn = p2.creatures.find { _1.name == "Eldrazi Spawn" }

    expect(spawn.activated_abilities.any? { _1.is_a?(Magic::TapManaAbility) }).to be(false)
  end
end
