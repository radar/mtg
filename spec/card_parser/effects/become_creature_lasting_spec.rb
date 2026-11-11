# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{4}: ~ becomes a 3/3 creature with vigilance and all creature types. It's still a land.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Soulstone\nLand\n{T}: Add {C}.\n{4}: This land becomes a 3/3 creature with vigilance and all creature types. It's still a land.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSoulstone)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:land) { ResolvePermanent("Parsed Soulstone", owner: p1) }

  def animate
    p1.add_mana(red: 4)
    p1.activate_ability(ability: land.activated_abilities.last) { _1.pay_mana(generic: { red: 4 }) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "is not a creature before activating" do
    expect(land).not_to be_creature
  end

  it "becomes a 3/3 vigilant land creature with all creature types" do
    animate

    expect(land).to be_creature
    expect(land).to be_land
    expect([land.power, land.toughness]).to eq([3, 3])
    expect(land).to have_keyword(Magic::Cards::Keywords::VIGILANCE)
    expect(land.type?("Elf")).to eq(true)
    expect(land.type?("Dragon")).to eq(true)
  end

  it "stays a creature after the turn ends" do
    animate
    current_turn.end!
    current_turn.cleanup!
    game.next_turn

    expect(land).to be_creature
    expect([land.power, land.toughness]).to eq([3, 3])
    expect(land).to have_keyword(Magic::Cards::Keywords::VIGILANCE)
  end
end
