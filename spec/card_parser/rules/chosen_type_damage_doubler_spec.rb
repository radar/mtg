# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Double all damage that sources you control of the chosen type would deal.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Doubling Stone {3}\nEnchantment\nAs ~ enters, choose a creature type.\nDouble all damage that sources you control of the chosen type would deal.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDoublingStone)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Doubling Stone", owner: p1)
    game.resolve_choice!(creature_type: "Pegasus")
    game.tick!
  end

  def hit_with(name, owner: p1)
    creature = ResolvePermanent(name, owner:)
    victim = owner == p1 ? p2 : p1
    creature.trigger_effect(:deal_damage, damage: 2, target: victim)
    game.settle!
    victim
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "doubles damage from a source of the chosen type" do
    expect { hit_with("Vryn Wingmare") }.to change { p2.life }.by(-4)
  end

  it "does not double damage from other sources" do
    expect { hit_with("Grizzly Bears") }.to change { p2.life }.by(-2)
  end

  it "does not double damage from the opponent's sources of the chosen type" do
    expect { hit_with("Vryn Wingmare", owner: p2) }.to change { p1.life }.by(-2)
  end
end
