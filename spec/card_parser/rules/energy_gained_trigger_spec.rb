# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you get one or more {E}, ~ deals that much damage to any target" do
  include_context "two player game"

  let(:text) do
    "Parsed Energy Zapper {1}{R}\nEnchantment\nWhenever you get one or more {E}, ~ deals that much damage to any target.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEnergyZapper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    ResolvePermanent("Parsed Energy Zapper", owner: p1)
    go_to_main_phase!
  end

  def gain_energy(player, amount)
    player.add_counter("energy", amount:)
    game.notify!(Magic::Events::CounterAddedToPlayer.new(source: nil, player:, counter_type: "energy", amount:))
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "deals damage equal to the energy gained" do
    gain_energy(p1, 3)
    game.stack.resolve! until game.stack.empty?
    game.resolve_choice!(target: p2)
    game.settle!

    expect(p2.life).to eq(17)
  end

  it "ignores the opponent gaining energy" do
    life = p2.life
    gain_energy(p2, 2)

    expect(p2.life).to eq(life)
    expect(game.choices).to be_empty
  end
end
