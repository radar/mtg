# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Mutagen do
  include_context "two player game"

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:opposing) { ResolvePermanent("Wood Elves", owner: p2) }
  let!(:mutagen) do
    bears.create_token(token: described_class)
    game.settle!
    p1.permanents.by_name("Mutagen").first
  end

  def activate(target)
    p1.add_mana(green: 1)
    p1.activate_ability(ability: mutagen.activated_abilities.first) do
      _1.pay_mana(generic: { green: 1 }).targeting(target)
    end
  end

  it "is an artifact Mutagen token" do
    expect(mutagen).to be_token
    expect(mutagen.type?("Artifact")).to eq(true)
    expect(mutagen.type?("Mutagen")).to eq(true)
  end

  it "puts a +1/+1 counter on target creature, any controller" do
    go_to_main_phase!
    activate(opposing)
    game.stack.resolve!

    expect(opposing.power).to eq(2)
    expect(p1.permanents.by_name("Mutagen")).to be_empty
  end

  it "can only be activated as a sorcery" do
    expect { activate(bears) }.to raise_error(Magic::IllegalAction)
  end
end
